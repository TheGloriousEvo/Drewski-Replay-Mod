const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {Worker,isMainThread,parentPort,workerData}=require('node:worker_threads');
const {availableParallelism}=require('node:os');
const {encodeMoves}=require('./move-pages.cjs');
const {nativePage}=require('./native-carrier.cjs');
function legacyLibrary(){return require("./pbo-runtime.cjs");}
const marker=Buffer.from('/*DR366*/[]');
const literal=(name,body)=>({name,method:0,raw:0,body});
function patchReader(e,source){
    const anchor='private _page=loadFile ("replay\\"+_name);';assert.equal(source.split(anchor).length,2,'Unexpected replay page reader');
    const extra=`
    if (_page isEqualTo "/*DR366*/[]") exitWith {
        private _blocks=call compileScript ["replay\\"+_name,false];
        if (isNil "_blocks" || {!(_blocks isEqualType [])} || {_blocks isEqualTo []}) then {throw format ["Missing compiled replay page %1",_name]};
        private _texts=_blocks apply {
            private _s=controlNull ctrlWebBrowserAction ["Inflate",[_x] call DRM366_fnc_base64];
            if (isNil "_s" || {_s isEqualTo ""}) then {throw format ["Unreadable compressed replay page %1",_name]};_s
        };
        _texts joinString ""
    };`;
    return literal(e.name,Buffer.from(fs.readFileSync(path.join(__dirname,'carrier-reader.sqf'),'utf8')+'\n'+source.replace(anchor,anchor+extra)+'\n'+fs.readFileSync(path.join(__dirname,'move-reader.sqf'),'utf8')));
}
function patchMoves(e,source){
    const re=/parseSimpleArray\s*\(\s*(\[format\s*\["moves\\%1\.sqf",\s*_g\]\])\s+call BR116_fnc_readPage\s*\)/gi;
    assert.equal([...source.matchAll(re)].length,1,'Move schedule must already be read from the mission');
    return literal(e.name,Buffer.from(source.replace(re,'($1 call DRM366_fnc_readMoves)')));
}
function preparePage(name,content,originalSize,quality){
    const move=/^replay\\moves\\/i.test(name);
    let raw=content;
    if(move){try{raw=encodeMoves(content);}catch(error){if(!(error instanceof RangeError))throw error;}}
    const payload=nativePage(raw,quality),n=name+'c';
    if(payload.length+marker.length+21+Buffer.byteLength(n)>=originalSize)return null;
    return [literal(name,marker),literal(n,payload)];
}
if(!isMainThread && workerData?.task==='compact'){
    parentPort.on('message',e=>{try {parentPort.postMessage({result:preparePage(e.name,Buffer.from(e.input),e.originalSize,workerData.quality)});}catch(error){parentPort.postMessage({error:String(error.stack??error)});}});
}
async function compactEntries(entries,{quality=true,threads=Math.min(10,availableParallelism()),unpack,expandPage}={}){
    if(!unpack||!expandPage)({unpack,expandPage}=legacyLibrary());
    const out=entries.map(e=>[e]);const jobs=[];let moves=false;
    for(const [i,e] of entries.entries()){
        const key=e.name.toLowerCase();
        if(/^replay\\(?:chunks|state-blocks|moves|atlas)\\[^\\]+\.sqf$/.test(key)){
            jobs.push(i);if(key.startsWith('replay\\moves\\'))moves=true;
        }
    }
    const reader=entries.findIndex(e=>e.name.toLowerCase()==='replay\\read117.sqf');assert(reader>=0);
    out[reader]=[patchReader(entries[reader],unpack(entries[reader]).toString('utf8'))];
    if(moves){const ix=entries.findIndex(e=>e.name.toLowerCase()==='replay\\layer116.sqf');assert(ix>=0);out[ix]=[patchMoves(entries[ix],unpack(entries[ix]).toString('utf8'))];}
    let next=0;
    async function compress(){
        const w=new Worker(__filename,{workerData:{task:'compact',quality}});
        try{while(next<jobs.length){const i=jobs[next++],e=entries[i];
            // A PBO member is normally a slice of the full PBO. Copy only this member.
            const input=Uint8Array.from(expandPage(unpack(e)));
            const variants=await new Promise((resolve,reject)=>{
                const fail=error=>{w.off('message',success);reject(error);};
                const success=m=>{w.off('error',fail);m.error?reject(new Error(m.error)):resolve(m.result);};
                w.once('message',success);w.once('error',fail);w.postMessage({name:e.name,originalSize:e.body.length,input},[input.buffer]);
            });
            if(variants)out[i]=variants.map(v=>({...v,body:Buffer.from(v.body)}));
        }}finally{await w.terminate();}
    }
    await Promise.all(Array.from({length:Math.max(1,Math.min(threads,jobs.length))},compress));
    return out.flat();
}
module.exports={compactEntries,preparePage,patchReader,patchMoves};
