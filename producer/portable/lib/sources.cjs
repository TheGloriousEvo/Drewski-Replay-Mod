const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {createHash}=require('node:crypto'),{deflateSync}=require('node:zlib');
const {unpack,member,sha}=require('./pbo-runtime.cjs'),{read}=require('./bank-reader.cjs');
const bankList = /"BR117Core"\s*,\s*"BR116Layer"\s*,\s*"(dr365b\d+)"/i;
const classicBanks = /"BR117Core"\s*,\s*"BR116Layer"/i;

const text = e => unpack(e).toString('utf8');

function replaceOnce(source, anchor, value) {
  const matches = typeof anchor === 'string' ? source.split(anchor).length - 1 :
    [...source.matchAll(new RegExp(anchor.source, anchor.flags.replace('g','')+'g'))].length;
  assert.equal(matches, 1, 'Unexpected replay format at ' + anchor);
  return source.replace(anchor, () => value);
}
function page(name, data) {
  const raw = Buffer.from(JSON.stringify(data)), blocks = [];
  for (let j=0; j<raw.length; j+=524288)
    blocks.push(deflateSync(raw.subarray(j,j+524288), {level:9}).toString('base64'));
  return member(name, '~Z362~'+blocks.join('\n'), false);
}
function discover(input, bankDir, entries) {
  const sqm = entries.find(e=>e.name.toLowerCase()==='mission.sqm');
  assert(sqm, 'Input has no mission.sqm');
  const match = text(sqm).match(bankList);
  const legacy = !match && classicBanks.test(text(sqm));
  if (!match && !legacy) {
    const error = new Error('Input has no recognized 3.6.5 animation-bank dependency');
    error.code='OTHER_LAYOUT';
    throw error;
  }
  const id = legacy?'br117core':match[1].toLowerCase();
  const parent = path.dirname(input);
  const dirs = [bankDir, parent, path.join(parent,'addons'),
    path.join(parent,'@DrewskiReplayMod','addons'),path.join(parent,'..','@DrewskiReplayMod','addons')].filter(Boolean);
  for (const dir of dirs) {
    const file = path.join(dir,id+'.pbo');
    if (fs.existsSync(file)) return {id,file,legacy};
  }
  throw new Error('Cannot find original converter bank '+id+'.pbo beside the mission or its original mod. Set --bank-dir.');
}
function loadCurves(bank) {
  const files = new Map(read(bank.file).map(e=>[e.name.toLowerCase(),e.data]));
  const cfg = files.get('config.cpp');
  assert(cfg,'Missing converter bank config');
  const sources = [], claimed = new Set();
  for (const match of cfg.toString().matchAll(/class (DR365\w+|BR117A\w+):BR117Gesture\{file="\\([^\\"]+)\\([^"]+)";mask="BR117(Upper|Stance)"/g)) {
    const [ ,id,prefix,file,mask] = match;
    assert.equal(prefix.toLowerCase(),bank.id);
    const key=file.toLowerCase(),bytes=files.get(key);
    assert(bytes?.length,'Animation absent: '+file);
    claimed.add(key);sources.push({id,mask,bytes});
  }
  assert.equal(claimed.size,[...files.keys()].filter(n=>n.endsWith('.rtm')).length,'Unexpected RTM class declaration');
  return sources;
}
function loadBanks(bank) {
  const bankFiles=[bank.file];
  let items, pages=[], specialId='';
  if(bank.legacy){
    const core=read(bank.file);
    pages=core.filter(e=>/^pages\\\d+\.sqf$/i.test(e.name)).map(e=>[Number(e.name.match(/\d+/)[0]),e.data]);
    pages.sort((a,b)=>a[0]-b[0]);assert(pages.length,'Missing legacy motion pages');
    items=[];
    for(const [i,data] of pages){
      assert(i>=0 && data.length);
      const id='br117g'+i,file=path.join(path.dirname(bank.file),id+'.pbo');
      bankFiles.push(file);items.push(...loadCurves({id,file}));
    }
    const special=path.join(path.dirname(bank.file),'br116layer.pbo');
    bankFiles.push(special);const e=read(special).filter(e=>e.name.toLowerCase().endsWith('.rtm'));
    assert.equal(e.length,1,'Unsupported legacy full-body layer');
    specialId=path.win32.basename(e[0].name,'.rtm');
    assert(/^BR116G\d+$/i.test(specialId));
    items.push({id:specialId,mask:'Full',bytes:e[0].data});
  }else items=loadCurves(bank);
  const bankHashes=bankFiles.map(f=>[path.basename(f).toLowerCase(),digest(f)]);

  return {items,pages,specialId,bankHash:bank.legacy?sha(JSON.stringify(bankHashes)):bankHashes[0][1]};
}
function digest(file) {
  const hash=createHash('sha256'),buf=Buffer.allocUnsafe(4*1024*1024),fd=fs.openSync(file,'r');
  try{let n;while((n=fs.readSync(fd,buf,0,buf.length,null))>0)hash.update(buf.subarray(0,n));}
  finally{fs.closeSync(fd);}
  return hash.digest('hex');
}

module.exports={loadBanks,bankList,classicBanks,discover,replaceOnce,page,text,digest};
