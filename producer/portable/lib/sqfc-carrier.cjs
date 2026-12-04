const fs = require('node:fs');
const path = require('node:path');
const z = require('node:zlib');
const u32 = n=>{const a=Buffer.alloc(4);a.writeUInt32LE(n);return a;};
const str = bytes=>{const a=Buffer.alloc(3);a.writeUIntLE(bytes.length,0,3);return Buffer.concat([a,bytes]);};
// SQFC v1. Constant 1 is the array. Its main program has exactly one Push.
function constant(data) {
  if(Array.isArray(data))return Buffer.concat([Buffer.from([4]),u32(data.length),...data.map(constant)]);
  return Buffer.concat([Buffer.from([1]),str(data)]);
}
function sqfc(data) {
  return Buffer.concat([u32(1),Buffer.from([5,2,0,0,0,2,19,0,0,17,0,0]),Buffer.from([0,3,0,1]),str(Buffer.from('[]')),
    constant(data), Buffer.from([0]),u32(0),u32(0),u32(2),Buffer.from([0,1,1,0,2,1,0]),str(Buffer.from('data')),Buffer.from([3]),u32(2),u32(0)]);
}
function readLiteral(bytes) {
  const lead=Buffer.concat([u32(1),Buffer.from([5,2,0,0,0,2,19,0,0,17,0,0,0,3,0,1]),str(Buffer.from('[]'))]);
  const end=Buffer.concat([Buffer.from([0]),u32(0),u32(0),u32(2),Buffer.from([0,1,1,0,2,1,0]),str(Buffer.from('data')),Buffer.from([3]),u32(2),u32(0)]);
  if(!bytes.subarray(0,lead.length).equals(lead)||!bytes.subarray(-end.length).equals(end))throw Error('Unexpected compiled program');
  let p=lead.length;const limit=bytes.length-end.length;
  function read(depth){
    if(depth>5||p>=limit)throw Error('Invalid compiled array');const code=bytes[p++];
    if(code===1){if(p+3>limit)throw Error('String header');const n=bytes.readUIntLE(p,3);p+=3;if(p+n>limit)throw Error('String payload');const s=bytes.subarray(p,p+n);p+=n;return s;}
    if(code!==4||p+4>limit)throw Error('Invalid compiled literal');const n=bytes.readUInt32LE(p);p+=4;if(n>limit-p)throw Error('Array size');return Array.from({length:n},()=>read(depth+1));
  }
  const value=read(0);if(p!==limit)throw Error('Unexpected compiled data');return value;
}
// Alternating [binary aligned to 3 bytes, literal base64 for zero-bearing triplets].
// Each run can be separately converted to Base64 and joined without inner padding.
function splitTriples(buf) {
  const out=[];let first=0,inZero=false;
  for(let i=0;i<buf.length;i+=3){const zero=buf.subarray(i,i+3).includes(0);if(zero!==inZero){const part=buf.subarray(first,i);out.push(inZero?Buffer.from(part.toString('base64')):part);inZero=zero;first=i;}}
  const tail=buf.subarray(first);out.push(inZero?Buffer.from(tail.toString('base64')):tail);return out;
}
// One native ToBase64 call handles every safe triple. A small table restores
// the exceptions at their original offsets. Gaps in triples fit in <=4 digits.
function gather(buf) {
  const runs=[],exceptions=[],gaps=[];let at=0;
  for(let i=0;i<buf.length;i+=3){const v=buf.subarray(i,i+3);if(!v.includes(0))continue;
    runs.push(buf.subarray(at,i));gaps.push((i-at)/3);exceptions.push(v.toString('base64'));at=i+3;
  }
  runs.push(buf.subarray(at));const digits=[];
  let max=gaps.reduce((v,e)=>Math.max(v,e),0);
  do{digits.push(Buffer.from(gaps.map(n=>35+n%57)));for(let i=0;i<gaps.length;i++)gaps[i]=Math.floor(gaps[i]/57);max=Math.floor(max/57);}while(max);
  return [Buffer.concat(runs),Buffer.from(exceptions.join('')),...digits];
}
function ungather(p){
  const bulk=p[0].toString('base64'),exceptions=p[1].toString('ascii'),digits=p.slice(2),parts=[];let k=0;
  for(let i=0;i<digits[0].length;i++){let gap=0;for(let d=0;d<digits.length;d++)gap+=(digits[d][i]-35)*57**d;
    parts.push(bulk.slice(k,k+gap*4),exceptions.slice(i*4,i*4+4));k+=gap*4;}
  parts.push(bulk.slice(k));return parts.join('');
}

module.exports={sqfc,readLiteral,gather,ungather};
