const {bmtr,writeBmtr}=require('./formats.cjs');
const parents=require('./skeleton.json');
const names=Object.keys(parents),parent=names.map(n=>names.indexOf(parents[n])),N=names.length,empty=()=>new Float64Array(7*N);
const rest=empty();for(let j=0;j<N;j++)rest[7*j+3]=1;
const compose=(a,b)=>[a[3]*b[0]+a[0]*b[3]+a[1]*b[2]-a[2]*b[1],a[3]*b[1]-a[0]*b[2]+a[1]*b[3]+a[2]*b[0],a[3]*b[2]+a[0]*b[1]-a[1]*b[0]+a[2]*b[3],a[3]*b[3]-a[0]*b[0]-a[1]*b[1]-a[2]*b[2]];
const inv=q=>[-q[0],-q[1],-q[2],q[3]];
const rot=(q,v)=>{const [a,b,c,w]=q,[x,y,z]=v,tx=2*(b*z-c*y),ty=2*(c*x-a*z),tz=2*(a*y-b*x);return [x+w*tx+b*tz-c*ty,y+w*ty+c*tx-a*tz,z+w*tz+a*ty-b*tx];};
const add=(a,b)=>a.map((x,i)=>x+b[i]),sub=(a,b)=>a.map((x,i)=>x-b[i]);
const half=new Float64Array(65536);for(let i=0;i<65536;i++){const e=(i>>10)&31,f=i&1023;half[i]=(i&32768?-1:1)*(e?2**(e-15)*(1+f/1024):2**-14*f/1024);}
function packHalf(x){const sign=x<0?32768:0;x=Math.abs(x);if(x<2**-14)return sign+Math.round(x*2**24);const e=Math.floor(Math.log2(x));return sign+((e+15)<<10)+Math.round((x/2**e-1)*1024);}
function decode(bytes){
 const a=bmtr(bytes),ids=a.bones.map(b=>names.indexOf(b.toLowerCase()));
 if(ids.includes(-1))throw Error('Missing skeleton parent');
 return {times:a.frames.map((_,i)=>a.phases.readFloatLE(i*4)),frames:a.frames.map(raw=>{const out=rest.slice();ids.forEach((id,j)=>{const k=id*7,i=j*14;
 const q=[-raw.readInt16LE(i),-raw.readInt16LE(i+4),raw.readInt16LE(i+2),raw.readInt16LE(i+6)],m=Math.hypot(...q);out.set(q.map(v=>v/m),k);
 out[k+4]=-half[raw.readUInt16LE(i+8)];out[k+5]=-half[raw.readUInt16LE(i+12)];out[k+6]=half[raw.readUInt16LE(i+10)];
 });return out;})};
}
function mix(a,b,f){if(f<=0)return a;if(f>=1)return b;const out=empty(),g=1-f;for(let j=0;j<out.length;j+=7){const h=(a[j]*b[j]+a[j+1]*b[j+1]+a[j+2]*b[j+2]+a[j+3]*b[j+3]<0?-f:f);const x=g*a[j]+h*b[j],y=g*a[j+1]+h*b[j+1],z=g*a[j+2]+h*b[j+2],w=g*a[j+3]+h*b[j+3],m=1/Math.sqrt(x*x+y*y+z*z+w*w);out[j]=x*m;out[j+1]=y*m;out[j+2]=z*m;out[j+3]=w*m;for(let i=4;i<7;i++)out[j+i]=a[j+i]*g+b[j+i]*f;}return out;}
function sample(a,t){let l=0,h=a.times.length-1;while(l<h){let m=(l+h+1)>>1;if(a.times[m]<=t)l=m;else h=m-1;}const j=Math.min(l+1,a.times.length-1),dt=a.times[j]-a.times[l];return dt>0?mix(a.frames[l],a.frames[j],(t-a.times[l])/dt):a.frames[l];}
const gun=names.indexOf("weapon");
function absolutePose(frame){const cache=[];function get(i){if(cache[i])return cache[i];const k=7*i,local=Array.from(frame.subarray(k,k+4)),t=Array.from(frame.subarray(k+4,k+7));if(parent[i]<0)return cache[i]=[local,t];const [pq,pt]=get(parent[i]);return cache[i]=[compose(pq,local),add(pt,rot(pq,t))];}return get;}
function encode(frames,times){const phases=Buffer.alloc(frames.length*4);const packed=frames.map((v,i)=>{phases.writeFloatLE(times?times[i]:i/(frames.length-1),i*4);const data=Buffer.alloc(N*14);for(let j=0;j<N;j++){let k=j*7,d=j*14;data.writeInt16LE(Math.round(-v[k]*16384),d);data.writeInt16LE(Math.round(v[k+2]*16384),d+2);data.writeInt16LE(Math.round(-v[k+1]*16384),d+4);data.writeInt16LE(Math.round(v[k+3]*16384),d+6);data.writeUInt16LE(packHalf(-v[k+4]),d+8);data.writeUInt16LE(packHalf(v[k+6]),d+10);data.writeUInt16LE(packHalf(-v[k+5]),d+12);}return data;});
 return writeBmtr({flag:0,motion:Buffer.alloc(12),unused:0,bones:names,props:[],phases,frames:packed});}


module.exports={names,decode,mix,sample,absolutePose,rot,inv,gun,encode};
