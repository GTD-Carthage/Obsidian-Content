const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const N=W.brushes.length;
const B=new Array(N);
for(let i=0;i<N;i++){ B[i]=bbox(W.brushes[i]); }

// tolerance: ignore exact coplanar contact / float noise
const EPS = 0.01;

let pairs=0;
let depth_hist={};   // overlap depth -> count
let examples=[];

for(let i=0;i<N;i++){
  const a=B[i]; if(!a) continue;
  for(let j=i+1;j<N;j++){
    const b=B[j]; if(!b) continue;
    // axis overlap depths
    const ox = Math.min(a.mx[0],b.mx[0]) - Math.max(a.mn[0],b.mn[0]);
    const oy = Math.min(a.mx[1],b.mx[1]) - Math.max(a.mn[1],b.mn[1]);
    const oz = Math.min(a.mx[2],b.mx[2]) - Math.max(a.mn[2],b.mn[2]);
    if(ox>EPS && oy>EPS && oz>EPS){
      pairs++;
      const d = Math.min(ox,oy,oz);
      const bucket = d<1?'<1':d<2?'1-2':d<4?'2-4':d<8?'4-8':d<16?'8-16':d<32?'16-32':d<64?'32-64':'>=64';
      depth_hist[bucket]=(depth_hist[bucket]||0)+1;
      if(examples.length<12) examples.push([i,j,
        a.mn.map(x=>+x.toFixed(2)),a.mx.map(x=>+x.toFixed(2)),
        b.mn.map(x=>+x.toFixed(2)),b.mx.map(x=>+x.toFixed(2)),
        +d.toFixed(2),
        (W.brushes[i][0].tex||'').replace(/^.*\//,''),
        (W.brushes[j][0].tex||'').replace(/^.*\//,'')]);
    }
  }
}

console.log('world brushes:', N);
console.log('bbox-overlapping pairs (eps=0.01):', pairs);
console.log('overlap depth distribution:', depth_hist);
console.log('examples:');
for(const e of examples) console.log(e.join(' | '));