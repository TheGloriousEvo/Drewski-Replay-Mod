'use strict';
// Compare every exported session against trusted local receipts. No recordings are distributed.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const {openPbo,unpack,expandPage,sha}=require('../producer/portable/lib/pbo-runtime.cjs');
const {decodeNativePage}=require('../producer/portable/lib/native-carrier.cjs');
const {parseData}=require('../producer/bake/lib/sqf-data.cjs');
const [expected,actual,minChannels='0']=process.argv.slice(2);
function receipts(dir){
    const records=fs.readdirSync(dir).filter(f=>f.endsWith('.pbo.json')).map(f=>JSON.parse(fs.readFileSync(path.join(dir,f))));
    assert(records.length>0,'Missing replay receipts');
    assert.equal(new Set(records.map(r=>r.session)).size,records.length,'Duplicate session');
    return records.sort((a,b)=>a.session-b.session);
}
const baseline=receipts(expected),current=receipts(actual);
assert.deepEqual(current.map(r=>r.session),baseline.map(r=>r.session));
for(const [i,r] of current.entries()){
    const prev=baseline[i];
    for(const k of ['sourceSha256','durationMs','sourceQuality','bankSha256','replayDataPages','sourceCurves','scheduledCurves','sha256'])
        assert.deepEqual(r[k],prev[k],'Round '+r.session+' changed '+k);
    assert.equal(path.basename(r.file),r.file);
    const filename=path.join(actual,r.file);
    assert.equal(sha(fs.readFileSync(filename)),prev.sha256,'Replay bytes changed');
    const members=new Map(openPbo(filename).map(e=>[e.name.toLowerCase(),e]));
    const key='replay\\state-layouts.sqf';
    const raw=unpack(members.get(key));
    const content=raw.toString()==='/*DR366*/[]'?decodeNativePage(unpack(members.get(key+'c'))):expandPage(raw);
    const widths=parseData(content.toString()).map(v=>v.length);
    const max=Math.max(0,...widths);
    assert(max>=Number(minChannels),'Missing wide layouts');
    console.log(JSON.stringify({round:r.session,sha256:r.sha256,seconds:r.durationMs/1000,max,records:r.sourceQuality.records,originalDrops:r.sourceQuality.serverDropped,complete:r.sourceQuality.complete}));
}
