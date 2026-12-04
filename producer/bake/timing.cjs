const C=require("./lib/pose-codec.cjs"),pivots=require("./lib/bind-pivots.json"),assert=require("node:assert/strict");const clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
function lower(array,t,value){let lo=0,hi=array.length;while(lo<hi){const mid=(lo+hi)>>1;if(value(array[mid])<=t)lo=mid+1;else hi=mid;}return lo-1}
function stance(v){
 if(!v?.[0]||v[5]||v[10]>=0)return;
 const n=String(v[4]).toLowerCase(),tags=Array.from(n.matchAll(/(?:amov|aadj|aidl)(pknl|perc|ppne)m(stp|run|eva|spr|wlk|tac)/g),m=>[m[1],m[2]]);
 if(!tags.length||!n.match(/^(amov|aadj|aidl)/)||/getin|getout|uncon|injured/.test(n))return;
 return {n,from:tags[0][0],to:tags.at(-1)[0],gait:tags[0][1]};
}
function windows(states){
 const unique=[];for(const [t,v] of states){const cur=stance(v);if(!unique.length||unique.at(-1).s?.n!==cur?.n)unique.push({t,s:cur});}
 const ranges=[];
 for(let i=1;i<unique.length;i++){
   const a=unique[i-1].s,b=unique[i].s;if(!a||!b)continue;
   const t=unique[i].t,end=unique[i+1]?.t??t+1500;
   if(b.from!==b.to){ranges.push([t-100,Math.min(t+1850,end)+160]);}
   else if(b.from!==a.to){ranges.push([t-110,t+510]);}
   else if(b.from==='pknl'&&a.to===a.from&&((a.gait==='stp')!==(b.gait==='stp'))){ranges.push([t-60,t+370]);}
 }
 const result=[];for(const [a,b] of ranges){const last=result.at(-1);if(last&&a<=last[1])last[1]=Math.max(last[1],b);else result.push([a,b]);}
 return result;
}
const bones=['head','spine3','pelvis'].map(n=>[C.names.indexOf(n),pivots[n].centre]);
// Only decode and measure the game clip once for each requested asset.
function curve(clip,t){
 const j=clamp(lower(clip.times,t,x=>x),0,clip.times.length-1);
 function points(k){if(!clip.anchors.has(k)){const at=C.absolutePose(clip.frames[k]);clip.anchors.set(k,bones.map(([id,p])=>{const [q,tr]=at(id);return C.rot(q,p).map((v,i)=>v+tr[i]);}));}return clip.anchors.get(k);}
 const next=Math.min(j+1,clip.times.length-1),a=points(j),b=points(next),f=clamp((t-clip.times[j])/(clip.times[next]-clip.times[j]||1),0,1);
 return a.map((p,k)=>p.map((v,i)=>v+(b[k][i]-v)*f));
}
function pitch(v){return Math.atan2(v[2],Math.hypot(v[0],v[1]))*180/Math.PI}
function pitchAt(samples,t,slot){
 const i=lower(samples,t,p=>p[1]);if(i<0)return 0;
 const a=samples[i],b=samples[i+1]||a,f=clamp((t-a[1])/(b[1]-a[1]||1),0,1);
 return pitch(a[slot])+f*(pitch(b[slot])-pitch(a[slot]));
}
function mapping(start,end,clip,row,poses){
 const n=Math.ceil((end-start)/25),step=(end-start)/n;if(n<4)return;
 const at=Array.from({length:n+1},(_,j)=>curve(clip,(start+j*step-row[3])/(row[4]-row[3])));
 const mass=Array.from({length:n},(_,i)=>.00035*step+at[i].reduce((s,p,k)=>s+[.48,.32,.20][k]*Math.hypot(...p.map((v,j)=>v-at[i+1][k][j])),0));
 const radius=Math.min(n-1,Math.ceil(250/step)),blur=new Array(n).fill(0);
 for(let i=0;i<n;i++){let sum=0;const left=Math.max(0,i-radius),right=Math.min(n-1,i+radius);
 for(let j=left;j<=right;j++)sum+=Math.exp(-.5*((i-j)*step/115)**2);
 for(let j=left;j<=right;j++)blur[j]+=mass[i]*Math.exp(-.5*((i-j)*step/115)**2)/sum;
 }
 let target=0,j=0,acc=0;const offsets=[0];
 for(let i=1;i<n;i++){target+=blur[i-1];while(j<n-1&&target>acc+mass[j])acc+=mass[j++];
 offsets.push((j+(target-acc)/mass[j]-i)*step);}
 offsets.push(0);
 // Keep orientation close to this instant in the recording, and avoid a new
 // speed discontinuity at the seam. The cap is per interval, never cumulative.
 let strength=1;
 for(let i=1;i<n;i++){
 const t=start+i*step,off=offsets[i];if(Math.abs(off)<1)continue;
 strength=Math.min(strength,125/Math.abs(off));
 for(const [slot,limit] of [[9,1.5],[7,2.5]]){
 const delta=Math.abs(pitchAt(poses,t,slot)-pitchAt(poses,t+off,slot));if(delta>limit)strength=Math.min(strength,limit/delta);
 }
 }
 // Scale the entire curve together. Per-knot clipping introduced a second
 // acceleration peak in the recorded crouch-to-prone transition.
 for(let i=1;i<=n;i++){
 const slope=(offsets[i]-offsets[i-1])/step;
 if(slope>0)strength=Math.min(strength,1.0/slope);else if(slope<0)strength=Math.min(strength,-.72/slope);
 }
 const shifts=offsets.map(v=>Math.round(v*strength));
 if(Math.max(...shifts.map(Math.abs))<4)return;
 for(let i=1;i<=n;i++)assert(step+shifts[i]-shifts[i-1]>0);
 return [start,end,shifts];
}
function knots(raw,loop){
 if(raw.length<3)return raw;
 const unwrap=[raw[0][1]];
 for(let i=1;i<raw.length;i++){let delta=raw[i][1]-raw[i-1][1];if(loop&&delta<-.5)delta++;unwrap.push(unwrap.at(-1)+delta);}
 const out=[raw[0]];let start=0;
 while(start<raw.length-1){
   let end=start+1;
   while(end+1<raw.length&&end-start<64){
     const j=end+1,v=unwrap[j]-unwrap[start];
     if(loop&&Math.abs(v)>.47)break;
     let ok=true;
     for(let k=start+1;k<j;k++){if(Math.abs(unwrap[start]+v*(raw[k][0]-raw[start][0])/(raw[j][0]-raw[start][0])-unwrap[k])>.001){ok=false;break;}}
     if(!ok)break;end=j;
   }
   out.push(raw[end]);start=end;
 }
 return out;
}
module.exports={windows,mapping,knots};