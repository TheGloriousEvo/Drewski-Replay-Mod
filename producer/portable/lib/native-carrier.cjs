const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib');
const {spawnSync}=require('node:child_process'),assert=require('node:assert/strict');
const {sqfc,readLiteral,gather,ungather}=require('./sqfc-carrier.cjs');
const helper=path.join(__dirname,'deflate-helper.exe');
const library=path.join(__dirname,'deflate.dll');
function deflate(bytes,quality){
    if(!quality || process.platform!=='win32' || !fs.existsSync(helper) || !fs.existsSync(library))return zlib.deflateSync(bytes,{level:9});
    const n=Buffer.alloc(4);n.writeUInt32LE(bytes.length);
    const r=spawnSync(helper,[library],{input:Buffer.concat([n,bytes]),maxBuffer:4*1024*1024,windowsHide:true});
    assert.equal(r.status,0,`Native compression failed (${r.error?.message??r.status})`);
    const out=r.stdout.subarray(4);assert.equal(out.length,r.stdout.readUInt32LE(0));return out;
}
function nativePage(raw,quality=true){
    const blocks=[];
    for(let i=0;i<raw.length;){
        let j=Math.min(i+800000,raw.length);while(j<raw.length && (raw[j]&192)===128)j--;
        const segment=raw.subarray(i,j),z=deflate(segment,quality),parts=gather(z);
        blocks.push(parts);i=j;
    }
    const artifact=sqfc(blocks);assert(decodeNativePage(artifact).equals(raw));return artifact;
}
function decodeNativePage(artifact){return Buffer.concat(readLiteral(artifact).map(parts=>zlib.inflateSync(Buffer.from(ungather(parts),'base64'),{maxOutputLength:800000})));}
module.exports={nativePage,decodeNativePage};
