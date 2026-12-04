'use strict';

const fs = require('node:fs');
const assert = require('node:assert/strict');
const {deflateSync,constants} = require('node:zlib');
const {Worker,isMainThread,workerData,parentPort} = require('node:worker_threads');
const {encodeChunk} = require('./track-columns.cjs');
const {candidateStatePage} = require('./state-columns.cjs');
const {member,expandPage,unpack} = require('./pbo-runtime.cjs');

// These representations already have independent decoders in the mission.
// Both transforms prove recovery of the source rows before returning a candidate.
function prepare(entry) {
    const raw = fs.readFileSync(entry.file);
    const candidate = entry.name.startsWith('replay\\chunks\\') ? encodeChunk(raw) : candidateStatePage(entry.name,raw);
    let best = null;
    for (const content of [raw,candidate]) {
        if (!content) continue;
        const native = member(entry.name,content);
        if (!best || native.body.length < best.body.length) {
            assert(unpack(native).equals(content));
            best = native;
        }
        const blocks = [];
        for (let i=0; i<content.length;) {
            let end = Math.min(i+524288, content.length);
            while (end<content.length && (content[end]&192)===128) end--;
            const block = content.subarray(i,end);
            const a = deflateSync(block,{level:9});
            const b = deflateSync(block,{level:9,strategy:constants.Z_FILTERED});
            blocks.push((a.length<=b.length?a:b).toString('base64'));
            i = end;
        }
        const zipped = Buffer.from('~Z362~'+blocks.join('\n'));
        if (zipped.length < best.body.length) {
            assert(expandPage(zipped).equals(content));
            best = {name:entry.name,method:0,raw:0,body:zipped};
        }
    }
    return best;
}

async function prepareData(entries, threads) {
    const out = entries.slice();
    const jobs = out.map((e,i)=>e.file ? i : -1).filter(i=>i>=0);
    let cursor = 0;
    const workers = [];
    async function run() {
        const worker = new Worker(__filename,{workerData:'encode'});
        workers.push(worker);
        while(cursor<jobs.length) {
            const index = jobs[cursor++];
            const result = await new Promise((resolve,reject)=>{
                const fail = error => {clean();reject(error);};
                const stopped = code => fail(new Error('Page worker exited with code '+code));
                const done = message => {clean();message.error ? reject(new Error(message.error)) : resolve(message);};
                function clean(){ worker.off('message',done);worker.off('error',fail);worker.off('exit',stopped); }
                worker.once('error',fail);worker.once('exit',stopped);worker.once('message',done);
                worker.postMessage(entries[index]);
            });
            out[index] = {...result,body:Buffer.from(result.body)};
        }
    }
    try { await Promise.all(Array.from({length:Math.min(threads,jobs.length)},run)); }
    finally { await Promise.all(workers.map(w=>w.terminate())); }
    return out;
}

if (!isMainThread && workerData === 'encode') {
    parentPort.on('message',entry=>{
        try {
            const part = prepare(entry), body = Uint8Array.from(part.body);
            parentPort.postMessage({...part,body},[body.buffer]);
        } catch (error) { parentPort.postMessage({error:error.message}); }
    });
}
module.exports = {prepareData};
