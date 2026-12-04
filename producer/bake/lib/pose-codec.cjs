const base=require('./pose-base.cjs');
const parents=require('./skeleton.json');
const fits=require('./bind-pivots.json');
const {names,absolutePose,gun,rot,inv}=base;
const index=name=>names.indexOf(name);
const parent=names.map(n=>index(parents[n]));
const pivot=names.map(n=>fits[n].centre);
const sum=(a,b)=>a.map((x,i)=>x+b[i]);
const diff=(a,b)=>a.map((x,i)=>x-b[i]);
function product(a,b){
 const [x,y,z,w]=a,[u,v,s,t]=b;
 return [w*u+x*t+y*s-z*v,w*v-x*s+y*t+z*u,w*s+x*v-y*u+z*t,w*t-x*u-y*v-z*s];
}
// Rotate around the current centre of the joint, in its parent's posed
// coordinate system. Bone matrices operate on mesh coordinates; their
// translation column alone is not the location of the joint.
function turn(frame,id,worldRotation){
 const p=absolutePose(frame)(parent[id])[0],k=7*id;
 const local=product(product(inv(p),worldRotation),p);
 const old=frame.slice(k,k+4),q=product(local,old);
 const shift=diff(rot(old,pivot[id]),rot(q,pivot[id]));
 frame.set(q,k);frame.set(sum(Array.from(frame.slice(k+4,k+7)),shift),k+4);
}
function bend(frame,goal,axisInGun){
 const v=rot(absolutePose(frame)(gun)[0],axisInGun),horizontal=Math.hypot(v[0],v[1]);
 if(horizontal<.00001)return frame;
 const angle=goal-Math.atan2(v[2],horizontal);
 const out=frame.slice();
 // Both arms, the head, and the weapon share spine1 as an ancestor.
 // Moving only these two joints keeps the firing grip and shoulder spans rigid.
 for(const [id,share] of [[index('spine'),.30],[index('spine1'),.70]]){
  const half=angle*share*.5;
  turn(out,id,[Math.sin(half)*v[1]/horizontal,-Math.sin(half)*v[0]/horizontal,0,Math.cos(half)]);
 }
 return out;
}
function freeLook(frame,yaw,pitch){
 if(Math.abs(yaw)+Math.abs(pitch)<.0003)return frame;
 const out=frame.slice();
 for(const [id,share] of [[index('neck'),.32],[index('neck1'),.27],[index('head'),.41]]){
  const y=-yaw*share*.5,p=-pitch*share*.5;
  turn(out,id,product([0,0,Math.sin(y),Math.cos(y)],[Math.sin(p),0,0,Math.cos(p)]));
 }
 return out;
}
const attachments=names.map((_,i)=>i).filter(i=>fits[names[i]].p95<.01&&Math.hypot(...pivot[i])>.02);
function mix(a,b,f){
 const out=base.mix(a,b,f);
 if(f<=0||f>=1)return out;
 for(const id of attachments){
  const k=7*id,p=pivot[id],v=rot(a.subarray(k,k+4),p),w=rot(b.subarray(k,k+4),p),q=rot(out.subarray(k,k+4),p);
  for(let j=0;j<3;j++)out[k+4+j]+=(1-f)*v[j]+f*w[j]-q[j];
 }
 return out;
}
module.exports={...base,mix,bend,freeLook};
