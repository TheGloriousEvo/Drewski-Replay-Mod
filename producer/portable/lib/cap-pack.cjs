'use strict';
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {Worker,isMainThread,parentPort,workerData}=require('node:worker_threads');
const {availableParallelism}=require('node:os');
const {unpack,expandPage,member}=require('./pbo-runtime.cjs');
const {nativePage,decodeNativePage}=require('./native-carrier.cjs');
const {compressCheckpointGroup}=require('./checkpoint-dictionary.cjs');
const stub=Buffer.from('/*DR366*/[]'), signature='~DRC1';
const entryBytes=e=>21+Buffer.byteLength(e.name)+e.body.byteLength;
const pboBytes=entries=>42+entries.reduce((n,e)=>n+entryBytes(e),0);
const literal=(name,body)=>({name,body,raw:0,method:0});
const dictName=group=>'replay\\checkpoint-dicts\\'+group+'.sqf';

function expandCheckpoint(data,readPlainPage){
  if(data.toString('ascii',0,5)!==signature)return data;
  const text=data.toString('utf8');
  const newline=text.indexOf('\n'), group=text.slice(signature.length,newline);
  assert(newline>=6 && /^\d+$/.test(group),'Malformed checkpoint group header');
  const dict=readPlainPage(dictName(group)).toString('utf8').split('\n');
  const parts=text.slice(newline+1).split('~');
  assert(parts.length%2===1 && parts[0] && parts.at(-1),'Malformed checkpoint placeholders');
  for(let i=1;i<parts.length;i+=2){
    assert(/^\d+$/.test(parts[i]) && Number(parts[i])<dict.length,'Missing checkpoint literal');
    parts[i]=dict[Number(parts[i])];
  }
  return Buffer.from(parts.join(''));
}
function readPlainPage(index,name){
  const file=index.get(name);assert(file,'Missing replay page '+name);
  const data=unpack(file);
  if(!data.equals(stub))return expandPage(data);
  const compiled=index.get(name+'c');assert(compiled,'Missing compiled replay page '+name);
  return decodeNativePage(unpack(compiled));
}
function packGroup(job){
  const raw=job.pages.map(p=>Buffer.from(p.raw).toString('utf8'));
  const {pages,dictionary}=compressCheckpointGroup(raw);
  if(!dictionary || !pages.some((p,i)=>p!==raw[i]))return null;
  const group=String(job.group),dictBytes=Buffer.from(dictionary),key=dictName(group);
  const extra=[literal(key,stub),literal(key+'c',nativePage(dictBytes,job.quality))],changes=[];
  let before=0,after=extra.reduce((n,e)=>n+entryBytes(e),0);
  for(let i=0;i<pages.length;i++){
    if(pages[i]===raw[i])continue;
    const p=job.pages[i],bytes=Buffer.from(signature+group+'\n'+pages[i]);
    assert(expandCheckpoint(bytes,()=>dictBytes).equals(Buffer.from(p.raw)),'Checkpoint recovery mismatch '+p.name);
    const slot=[literal(p.name,stub),literal(p.name+'c',nativePage(bytes,job.quality))];
    const cost=slot.reduce((n,e)=>n+entryBytes(e),0);
    if(cost>=p.old)continue;
    before+=p.old;after+=cost;changes.push([p.name,...slot]);
  }
  return after<before?{extra,changes,saved:before-after,group:job.group}:null;
}
if(!isMainThread && workerData?.purpose==='checkpoints'){
  parentPort.on('message',job=>{try{parentPort.postMessage({ok:packGroup(job)});}catch(e){parentPort.postMessage({error:e.stack});}});
}
function assembleReader(file){
  const anchor='_texts joinString ""',source=unpack(file).toString('utf8');
  assert.equal(source.split(anchor).length,2,'Unexpected packed replay reader');
  const extra=fs.readFileSync(path.join(__dirname,'checkpoint-reader.sqf'),'utf8');
  return member(file.name,extra+'\n'+source.replace(anchor,'[(_texts joinString "")] call DR_portable_fnc_expandCheckpoint'));
}
async function compactToCap(entries,{cap=300*1024*1024,threads=Math.min(6,availableParallelism()),quality=true,onReport}={}){
  const before=pboBytes(entries);
  if(before<cap){if(onReport)onReport({before,after:before,groups:[]});return entries;}
  const byName=new Map(entries.map(e=>[e.name.toLowerCase(),e]));
  const grouped=new Map();
  for(const name of byName.keys()){
    const m=/^replay\\chunks\\(\d+)\.sqf$/.exec(name);if(!m)continue;
    const id=Math.floor(Number(m[1])/16);
    if(!grouped.has(id))grouped.set(id,[]);
    const e=byName.get(name),peer=byName.get(name+'c');
    grouped.get(id).push({name,old:entryBytes(e)+(peer?entryBytes(peer):0)});
  }
  const groups=[...grouped].map(([group,pages])=>({group,pages,old:pages.reduce((n,p)=>n+p.old,0)})).sort((a,b)=>b.old-a.old);
  const reader='replay\\read117.sqf',patched=assembleReader(byName.get(reader)),updated=new Map();
  let bytes=before+entryBytes(patched)-entryBytes(byName.get(reader)),next=0;
  const used=[];
  async function run(){
    const worker=new Worker(__filename,{workerData:{purpose:'checkpoints'}});
    try{while(next<groups.length){
      const g=groups[next++];
      const pages=g.pages.map(p=>({...p,raw:Uint8Array.from(readPlainPage(byName,p.name))}));
      const result=await new Promise((resolve,reject)=>{
        const done=r=>{worker.off('error',fail);r.error?reject(new Error(r.error)):resolve(r.ok);};
        const fail=e=>{worker.off('message',done);reject(e);};
        worker.once('message',done);worker.once('error',fail);
        worker.postMessage({group:g.group,pages,quality},pages.map(p=>p.raw.buffer));
      });
      if(!result)continue;
      used.push(result.group);bytes-=result.saved;
      for(const e of result.extra)updated.set(e.name,{...e,body:Buffer.from(e.body)});
      for(const [, ...pair] of result.changes)for(const e of pair)updated.set(e.name,{...e,body:Buffer.from(e.body)});
    }}finally{await worker.terminate();}
  }
  // Once compaction is necessary, retain every profitable group. This makes the
  // package deterministic with different thread counts and gives it more headroom.
  const workers=Math.min(groups.length,Math.max(1,threads));
  if(workers>0){
    await Promise.all(Array.from({length:workers},run));
  }
  if(!used.length){if(onReport)onReport({before,after:before,groups:[]});return entries;}
  updated.set(reader,patched);
  const out=entries.map(e=>updated.get(e.name.toLowerCase())||e);
  for(const [n,e] of [...updated].sort(([a],[b])=>a.localeCompare(b)))if(!byName.has(n))out.push(e);
  assert.equal(pboBytes(out),bytes,'Wrong final checkpoint payload size');
  const index=new Map(out.map(e=>[e.name.toLowerCase(),e]));
  for(const [name] of updated)if(/^replay\\chunks\\\d+\.sqf$/.test(name)){
    assert(expandCheckpoint(readPlainPage(index,name),n=>readPlainPage(index,n)).equals(readPlainPage(byName,name)),name);
  }
  if(onReport)onReport({before,after:bytes,saved:before-bytes,groups:used.sort((a,b)=>a-b)});
  return out;
}
module.exports={compactToCap,expandCheckpoint,readPlainPage,pboBytes};
