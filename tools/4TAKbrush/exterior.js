const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const N=W.brushes.length;
const B=new Array(N);
let gmn=[1e9,1e9,1e9],gmx=[-1e9,-1e9,-1e9];
for(let i=0;i<N;i++){
  B[i]=bbox(W.brushes[i]);
  if(!B[i])continue;
  for(let t=0;t<3;t++){gmn[t]=Math.min(gmn[t],B[i].mn[t]);gmx[t]=Math.max(gmx[t],B[i].mx[t]);}
}
console.log('world brushes:',N);
console.log('global bbox:',gmn.map(x=>+x.toFixed(0)),gmx.map(x=>+x.toFixed(0)));

// full-height columns: z-span > 400 (void columns were ~600 tall)
let tall=[];
for(let i=0;i<N;i++){const b=B[i];if(!b)continue;if(b.mx[2]-b.mn[2]>400){tall.push([i,b.mn.map(x=>+x.toFixed(0)),b.mx.map(x=>+x.toFixed(0)),(W.brushes[i][0].tex||'').replace(/^.*\//,'')]);}}
console.log('\nfull-height columns (z-span>400):',tall.length);
for(const t of tall.slice(0,20)) console.log(t.join(' | '));

// brushes whose bbox is entirely outside the "core" (estimate core as central 80% of global bbox)
// Simpler: report brushes far outside the dense cluster. Use median-ish approach: count brushes
// whose min corner is below 5% of global range or above 95%.
function outside(b){
  const rx=gmx[0]-gmn[0], ry=gmx[1]-gmn[1], rz=gmx[2]-gmn[2];
  return b.mn[0]<gmn[0]+rx*0.02 || b.mx[0]>gmx[0]-rx*0.02 ||
         b.mn[1]<gmn[1]+ry*0.02 || b.mx[1]>gmx[1]-ry*0.02 ||
         b.mn[2]<gmn[2]+rz*0.02 || b.mx[2]>gmx[2]-rz*0.02;
}
let outer=[];
for(let i=0;i<N;i++){const b=B[i];if(!b)continue;if(outside(b))outer.push([i,b.mn.map(x=>+x.toFixed(0)),b.mx.map(x=>+x.toFixed(0)),(W.brushes[i][0].tex||'').replace(/^.*\//,'')]);}
console.log('\nbrushes near/at global bbox edge (>2% margin):',outer.length);
for(const o of outer.slice(0,20)) console.log(o.join(' | '));