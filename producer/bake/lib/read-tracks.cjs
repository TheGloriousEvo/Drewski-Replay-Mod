const fs=require('node:fs'),path=require('node:path');
const {parseData}=require('./sqf-data.cjs');
// The compact mission uses a checkpoint dictionary and per-track columns.
// Include the two neighbouring chunks so sampling at a slice boundary has both endpoints.
function readTracks(root,from,to,playersOnly=true){
 const load=file=>parseData(fs.readFileSync(path.join(root,file+'.sqf'),'utf8'));
 const last=fs.readdirSync(path.join(root,'chunks')).filter(x=>/^\d+\.sqf$/.test(x)).length-1;
 const ids=new Set(),tracks=new Map(),pools=new Map();
 const get=id=>{if(!tracks.has(id))tracks.set(id,{poses:new Map(),states:new Map()});return tracks.get(id);};
 for(let i=Math.max(0,Math.floor(from/15000)-1);i<=Math.min(last,Math.floor(to/15000)+1);i++){
  const d=load('chunks/'+i),pi=Math.floor(i/16);
  if(!pools.has(pi)){pools.clear();pools.set(pi,load('state-blocks/pool'+pi));}const pool=pools.get(pi),lookup=new Map();
  for(const [n,ar] of load('state-blocks/'+i))ar.forEach((v,j)=>lookup.set(n+j,(typeof v==='number'?pool[v]:v)[1]));
  function register(def){if(def[5]===0&&(!playersOnly||def[7]))ids.add(def[2]);}
  for(const [id,def,m,refs,dead] of d[3]){register(def);if(!ids.has(id))continue;const t=get(id),v=lookup.get(refs[0]);
   if(Array.isArray(v)&&!t.states.has(d[2]))t.states.set(d[2],v);
   if(m?.[0]==='m'&&Array.isArray(m[9])&&!t.poses.has(m[1]))t.poses.set(m[1],m);
   if(dead&&v)t.states.set(d[2],[false,...v.slice(1)]);
  }
  for(const [,r] of d[6]){if(r[0]==='e')register(r);if(!ids.has(r[2]))continue;const t=get(r[2]);
   if(r[0]==='s'&&r[3]===0){const v=lookup.get(r[4]);if(v)t.states.set(r[1],v);}
   else if(r[0]==='k'||(r[0]==='a'&&!r[3]))t.states.set(r[1],[false,'','','','',false]);
  }
  const resolve=x=>typeof x==='number'?d[1][x]:x;
  for(const [id,blocks] of d[7]){if(!ids.has(id))continue;const t=get(id);
   for(const [tmpl,cols,rows] of blocks){const b=tmpl.map((v,j)=>j>=3?resolve(v):v);for(const row of rows){const a=b.slice();a[1]=d[2]+row[1];cols.forEach((c,j)=>a[c]=resolve(row[j+2]));if(a[0]==='m'&&Array.isArray(a[9]))t.poses.set(a[1],a);}}
  }
 }
 return [...tracks].map(([id,t])=>[id,{poses:[...t.poses.values()].sort((a,b)=>a[1]-b[1]),states:[...t.states].sort((a,b)=>a[0]-b[0])}]);
}
module.exports={readTracks};

