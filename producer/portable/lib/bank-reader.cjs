const fs=require('fs'),{createHash}=require('crypto'),path=require('path');
function read(file){
 let b=fs.readFileSync(file), p=0, ls=[];
 function z(){let q=b.indexOf(0,p);if(q<0)throw Error('header');let s=b.toString('latin1',p,q);p=q+1;return s}
 for(;;){let name=z(),method=b.readUInt32LE(p),raw=b.readUInt32LE(p+4),size=b.readUInt32LE(p+16);p+=20;
 if(!name){if(method===0x56657273){while(z())z();continue}break}ls.push({name,method,raw,size});}
 for(let o of ls){let s=b.subarray(p,p+o.size);p+=o.size;if(!o.method){o.data=s;continue}
 if(o.method!==0x43707273)throw Error('method');
 let r=Buffer.alloc(o.raw),i=0,j=0;while(j<r.length){let flag=s[i++];for(let k=0;k<8&&j<r.length;k++){if(flag&(1<<k))r[j++]=s[i++];else{let d=s[i++],a=s[i++];d|=(a&240)<<4;for(let n=3+(a&15);n--;){r[j]=d>j?32:r[j-d];j++;}}}}if(j!==r.length||i!==s.length-4)throw Error('lzss');let crc=0;for(const v of r)crc=(crc+v)>>>0;if(crc!==s.readUInt32LE(i))throw Error("member checksum: "+o.name);o.data=r;}
 return ls;
}
module.exports={read};
