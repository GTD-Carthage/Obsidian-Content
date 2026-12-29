const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const B=W.brushes.map(b=>bbox(b));
const pts=[[-928,16,-184],[-988,0,-116],[-988,-44,-48],[-988,-44,-32],[-988,-44,-16],[-984,-44,28],[-960,-24,8]];
// global bbox
let gmn=[1e9,1e9,1e9],gmx=[-1e9,-1e9,-1e9];
for(const b of B){if(!b)continue;for(let t=0;t<3;t++){gmn[t]=Math.min(gmn[t],b.mn[t]);gmx[t]=Math.max(gmx[t],b.mx[t]);}}
console.log('brushes',W.brushes.length,'global',gmn,gmx);
for(const p of pts){
 console.log('POINT',p);
 let found=[];
 for(let i=0;i<B.length;i++){const b=B[i];if(!b)continue;if(p.every((x,t)=>x>=b.mn[t]-2&&x<=b.mx[t]+2)){found.push([i,b.mn.map(x=>+x.toFixed(1)),b.mx.map(x=>+x.toFixed(1)),W.brushes[i].map(s=>s.tex.replace(/^.*\//,'')).slice(0,3).join(','),W.brushes[i].map(s=>s.flags&&s.flags.join(' ')).filter(Boolean)[0]]);}}
 console.log(found.slice(0,20));
}
// find brushes touching boundary near x<-900
let arr=[];
for(let i=0;i<B.length;i++){const b=B[i];if(!b)continue;if(b.mn[0]<-900&&b.mx[0]>-1050&&b.mn[1]<80&&b.mx[1]>-100){arr.push([i,b.mn.map(x=>+x.toFixed(0)),b.mx.map(x=>+x.toFixed(0)),W.brushes[i][0].tex]);}}
console.log('near region count',arr.length); for(const x of arr) console.log(...x);
