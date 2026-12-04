'use strict';
const assert=require('node:assert/strict');

// SQF tokens are retained verbatim, including doubled quotes, paths and exponents.
function parse(text) {
    const stack=[]; let root;
    for(const token of text.match(/"(?:[^"]|"")*"|\[|\]|[^,\[\]\s]+/g)||[]) {
        if(token===']'){assert(stack.length); stack.pop(); continue}
        const item=token==='['?[]:token;
        if(stack.length) stack[stack.length-1].push(item); else {assert(!root);root=item}
        if(Array.isArray(item))stack.push(item);
    }
    assert(!stack.length && Array.isArray(root));
    return root;
}
function serialize(x){return Array.isArray(x)?'['+x.map(serialize).join(',')+']':String(x)}
const integerLimit=16777215;
function channel(values) {
    const first=values[0];
    const dimension=Array.isArray(first)?first.length:1;
    if(!values.length || (Array.isArray(first)&&dimension===1) || ![1,2,3].includes(dimension))return [0,values];
    if(values.some(v=>dimension===1?Array.isArray(v):!Array.isArray(v)||v.length!==dimension))return [0,values];

    let decimals=0;
    const matrix=values.map(v=>(dimension===1?[v]:v).map(token=>{
        if(typeof token!=='string' || !/^-?\d+(?:\.\d{1,6})?$/.test(token) || token==='-0')return NaN;
        const point=token.indexOf('.');
        if(point>=0)decimals=Math.max(decimals,token.length-point-1);
        return Number(token);
    }));
    const scale=10**decimals, columns=Array.from({length:dimension},()=>[]);
    for(let axis=0;axis<dimension;axis++){
        const col=columns[axis];let last=0;
        for(const row of matrix){
            const number=row[axis],current=Math.round(number*scale),delta=current-last;
            if(!Number.isFinite(number) || Math.abs(current)>integerLimit || Math.abs(delta)>integerLimit ||
                    current/scale!==number || !Object.is(Math.fround(Math.fround(last)+Math.fround(delta)),current) ||
                    !Object.is(Math.fround(Math.fround(current)/Math.fround(scale)),Math.fround(number)))return [0,values];
            col.push(delta);last=current;
        }
    }
    return [dimension,scale,...columns];
}

function reconstruct(streams,index,accumulators) {
    const result=[];
    for(let i=0;i<streams.length;i++){
        const [kind,scale,...columns]=streams[i];
        if(kind===-1){result.push(result[scale]);continue}
        if(kind===0){result.push(scale[index]);continue}
        const acc=accumulators[i]??=Array(kind).fill(0);
        const v=columns.map((c,j)=>{
            acc[j]+=c[index]; return String(acc[j]/scale);
        });
        result.push(kind===1?v[0]:v);
    }
    return result;
}

const I=16777215;
function positiveInt(token) {
    return typeof token==='string' && /^(?:0|[1-9]\d*)$/.test(token) && Number(token)<=I;
}
function encodeFlightRun(run) {
    let scale=1;
    for(const {entry:[index,r]} of run){
        if(![index,r[1],r[5],r[6]].every(positiveInt))return null;
        for(const p of [r[7],r[8]]) {
            if(!Array.isArray(p)||p.length!==3)return null;
            for(const s of p) {
                if(typeof s!=='string'||! /^-?\d+(?:\.\d{1,5})?$/.test(s)||String(Number(s))!==s)return null;
                const dot=s.indexOf('.');
                if(dot>=0)scale=Math.max(scale,10**(s.length-1-dot));
            }
        }
    }
    const start=run[0].entry[1], origin=start[7], previous=[0,0,0,0,...origin.map(v=>Math.round(Number(v)*scale))];
    if(previous.some(v=>Math.abs(v)>I))return null;
    // Numeric parsing of the *integer* anchor determines decoding; p0 itself
    // is kept in its source form so no multiplication in the viewer is needed.
    const first=previous.slice(4);
    const cols=Array.from({length:7},()=>[]);
    for(const {slot,entry:[idx,r]} of run){
        const absolute=[slot,Number(idx),Number(r[1]),Number(r[6]),...r[8].map(v=>Math.round(Number(v)*scale))];
        for(let axis=0;axis<7;axis++){
            const a=absolute[axis],d=a-previous[axis];
            if(Math.abs(a)>I||Math.abs(d)>I||Math.fround(Math.fround(previous[axis])+Math.fround(d))!==a)return null;
            if(axis>=4 && (String(a/scale)!==r[8][axis-4] || !Object.is(Math.fround(a/Math.fround(scale)),Math.fround(Number(r[8][axis-4])))))return null;
            cols[axis].push(d); previous[axis]=a;
        }
    }
    return [start[2],start[4],start[5],origin,first,scale,cols];
}
function packFlights(ordered) {
    const groups=new Map(), runs=[], others=[];
    let matched=0;
    for(let slot=0;slot<ordered.length;slot++){
        const entry=ordered[slot],r=entry[1];
        if(r.length!==9||r[0]!=='"f"'||r[3]!=='"flight"'){others.push([slot,entry]);continue}
        const key=serialize([r[2],r[4]]);
        let run=groups.get(key),last=run?.at(-1)?.entry[1];
        if(!last || last[6]!==r[5] || serialize(last[8])!==serialize(r[7])){run=[];groups.set(key,run);runs.push(run)}
        run.push({slot,entry});matched++;
    }
    if(matched<40 || runs.length*2>matched)return null;
    const kept=[];
    for(const run of runs){const encoded=encodeFlightRun(run);if(encoded)kept.push(encoded);else for(const {slot,entry} of run)others.push([slot,entry])}
    if(!kept.length)return null;
    return ['"F362"',ordered.length,others,kept];
}
function expandFlightProof(f) {
    const output=Array(f[1]);
    for(const [i,entry] of f[2])output[i]=entry;
    for(const [actor,id,start,origin,seed,scale,cols] of f[3]){
        let t=start,pos=origin;
        const acc=[0,0,0,0,...seed];
        for(let j=0;j<cols[0].length;j++){
            cols.forEach((col,i)=>acc[i]=Math.fround(acc[i]+col[j]));
            const end=String(acc[3]),next=acc.slice(4).map(v=>String(v/scale));
            output[acc[0]]=[String(acc[1]),['"f"',String(acc[2]),actor,'"flight"',id,t,end,pos,next]];
            t=end;pos=next;
        }
    }
    return output;
}

function tryEncode(input) {
    const source=input.toString('utf8');
    if(!source.startsWith('["BT83",'))return null;
    const packet=parse(source);
    // Unexpected whitespace, malformed tokens, or unsupported page revisions are
    // kept entirely in their original format. Never normalize arbitrary SQF.
    if(packet.length!==9 || !Array.isArray(packet[1]) || !Array.isArray(packet[7]) ||
            serialize(packet)!==source.trim())return null;
    const pool=packet[1], groups=[];
    const resolve=v=>{
        if(Array.isArray(v))return v;
        assert(/^\d+$/.test(v) && Number(v)<pool.length,'invalid BT83 vector reference');
        return pool[Number(v)];
    };
    for(const group of packet[7]){
        if(!Array.isArray(group)||group.length!==2||!Array.isArray(group[1]))return null;
        const [id,runs]=group;
        const converted=[];
        for(const run of runs){
            if(!Array.isArray(run)||run.length!==3||!run.every(Array.isArray))return null;
            const [template,columns,samples]=run;
            if(!samples.length || template.length<3 ||
                    columns.some(c=>!/^\d+$/.test(c)||Number(c)<3||Number(c)>=template.length))return null;
            const t=template.slice(0,3).concat(template.slice(3).map(resolve));
            const expected=samples.map(row=>{
                assert(row.length===columns.length+2);
                return row.slice(0,2).concat(row.slice(2).map(resolve));
            });
            const streams=[],keys=new Map();
            for(let field=0;field<2+columns.length;field++){
                const values=expected.map(r=>r[field]);
                const key=field<2?null:serialize(values);
                if(key!==null && keys.has(key))streams.push([-1,keys.get(key)]);
                else {streams.push(channel(values));if(key!==null) keys.set(key,field)}
            }
            // Independent decoder comparison before a reduced page may be emitted.
            const accumulators=[];
            for(let i=0;i<expected.length;i++){
                const row=reconstruct(streams,i,accumulators);
                // Canonical decimals match byte-for-byte, including the sign of zero.
                // Rare noncanonical numerals stay in a raw channel or the raw page.
                if(serialize(row)!==serialize(expected[i]))return null;
            }
            converted.push([t,columns,streams]);
        }
        groups.push([id,converted]);
    }
    const result=['"D362"',[],...packet.slice(2,7),groups,packet[8]];
    const flights=packFlights(packet[6]);
    if(flights && serialize(expandFlightProof(flights))===serialize(packet[6])) result[6]=flights;
    return Buffer.from(serialize(result),'utf8');
}
function encodeChunk(input) {
    try {return tryEncode(input);}
    catch(error) {
        // Unrecognized input is preserved by the ordinary lossless page packer.
        if(error.code==='ERR_ASSERTION' || error instanceof TypeError)return null;
        throw error;
    }
}
module.exports={encodeChunk,parse,serialize};

