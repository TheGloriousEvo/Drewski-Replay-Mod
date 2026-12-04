'use strict';
const assert=require('node:assert/strict');
const sep='~',between='\n';
// Identify literal whole arrays inside a checkpoint without reparsing or reformatting any number.
function spans(s) {
  if(!s.startsWith('["D362"')||s.includes(sep)||s.includes(between))return [];
  let depth=0,field=0,quoted=false;const stack=[],nodes=[];
  for(let i=0;i<s.length;i++){
    const ch=s[i];
    if(quoted){if(ch==='\\')i++;else if(ch==='"')quoted=false;continue;}
    if(ch==='"'){quoted=true;continue;}
    if(ch==='['){depth++;if((field===3||field===7||field===8)&&depth>=3)stack.push(i);}
    else if(ch===']'){if((field===3||field===7||field===8)&&depth>=3){const start=stack.pop();if(i-start>=26 && i-start<=65535)nodes.push([start,i+1]);}depth--;}
    else if(ch===','&&depth===1)field++;
  }
  return nodes.sort((a,b)=>a[0]-b[0]||b[1]-a[1]);
}
function compressCheckpointGroup(raw) {
  const refs=new Map();
  const ranges=raw.map(spans);
  for(let p=0;p<raw.length;p++){
    const s=raw[p],seen=new Set();
    for(const [lo,hi] of ranges[p]){
      const v=s.slice(lo,hi);if(seen.has(v))continue;seen.add(v);
      refs.set(v,(refs.get(v)||0)+1);
    }
  }
  const candidates=[...refs].filter(([,count])=>count>=3).sort((a,b)=>b[1]-a[1]);
  const keys=new Set(candidates.map(x=>x[0])),index=new Map(),dict=[];
  const pages=raw.map((s,i)=>{
    const parts=[];let at=0;
    for(const [lo,hi] of ranges[i]){
      if(lo<=at)continue;
      const v=s.slice(lo,hi);if(!keys.has(v))continue;
      if(!index.has(v)){index.set(v,dict.length);dict.push(v);}
      parts.push(s.slice(at,lo),sep+index.get(v)+sep);at=hi;
    }
    parts.push(s.slice(at));return parts.join('');
  });
  for(let i=0;i<pages.length;i++){
    if(pages[i]===raw[i])continue;
    const pieces=pages[i].split(sep);for(let j=1;j<pieces.length;j+=2)pieces[j]=dict[Number(pieces[j])];
    assert(pieces.join('')===raw[i]);
  }
  return {pages,dictionary:dict.join(between)};
}
module.exports={compressCheckpointGroup};
