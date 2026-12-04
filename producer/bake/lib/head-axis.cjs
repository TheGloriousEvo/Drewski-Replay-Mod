const C=require('./pose-codec.cjs');
const parents=require('./skeleton.json');
const fits=require('./bind-pivots.json');
const chain=[['neck',.32],['neck1',.27],['head',.41]].map(([name,share])=>({
 id:C.names.indexOf(name),parent:C.names.indexOf(parents[name]),pivot:fits[name].centre,share
}));
function mul([x,y,z,w],[a,b,c,d]){return [w*a+x*d+y*c-z*b,w*b+y*d+z*a-x*c,w*c+z*d+x*b-y*a,w*d-x*a-y*b-z*c];}
// Model-bind forward is -Y. Turn only the head chain around its fitted joint pivots.
// Use the posed head after spine/rifle movement, including the sprint's natural lean.
function aimHead(frame,yaw,pitch){
 const facing=C.rot(C.absolutePose(frame)(chain[2].id)[0],[0,-1,0]);
 const target=[-Math.sin(yaw)*Math.cos(pitch),-Math.cos(yaw)*Math.cos(pitch),Math.sin(pitch)];
 const [x,y,z]=facing,[a,b,c]=target,axis=[y*c-z*b,z*a-x*c,x*b-y*a],len=Math.hypot(...axis);
 if(len<1e-6)return frame;
 const angle=Math.min(1.6,Math.atan2(len,x*a+y*b+z*c)),out=frame.slice();
 for(const {id,parent,pivot,share} of chain){
  const half=angle*share/2,delta=[...axis.map(v=>v/len*Math.sin(half)),Math.cos(half)];
  const pq=C.absolutePose(out)(parent)[0],local=mul(mul(C.inv(pq),delta),pq),k=id*7;
  const old=out.slice(k,k+4),next=mul(local,old),v=C.rot(old,pivot),w=C.rot(next,pivot);
  out.set(next,k);for(let i=0;i<3;i++)out[k+4+i]+=v[i]-w[i];
 }
 return out;
}
module.exports={aimHead};
