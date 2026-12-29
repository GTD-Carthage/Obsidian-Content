const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const N=W.brushes.length;
const B=new Array(N);
for(let i=0;i<N;i++){ B[i]=bbox(W.brushes[i]); }
const EPS=0.01;

const texpair={};
const tex1={};
let pairs=0;
const deep=[];
for(let i=0;i<N;i++){
  const a=B[i]; if(!a) continue;
  for(let j=i+1;j<N;j++){
    const b=B[j]; if(!b) continue;
    const ox=Math.min(a.mx[0],b.mx[0])-Math.max(a.mn[0],b.mn[0]);
    const oy=Math.min(a.mx[1],b.mx[1])-Math.max(a.mn[1],b.mn[1]);
    const oz=Math.min(a.mx[2],b.mx[2])-Math.max(a.mn[2],b.mn[2]);
    if(ox>EPS&&oy>EPS&&oz>EPS){
      pairs++;
      const t1=(W.brushes[i][0].tex||'').replace(/^.*\//,'');
      const t2=(W.brushes[j][0].tex||'').replace(/^.*\//,'');
      const key=[t1,t2].sort().join(' + ');
      texpair[key]=(texpair[key]||0)+1;
      tex1[t1]=(tex1[t1]||0)+1;
      const d=Math.min(ox,oy,oz);
      if(d>8) deep.push([i,j,d,t1,t2]);
    }
  }
}
console.log('total overlapping pairs:',pairs);
console.log('\nby texture pair (sorted):');
const sorted=Object.entries(texpair).sort((a,b)=>b[1]-a[1]);
for(const [k,v] of sorted.slice(0,30)) console.log(`  ${v.toString().padStart(5)}  ${k}`);
console.log('\nby first-brush texture (top 20):');
for(const [k,v] of Object.entries(tex1).sort((a,b)=>b[1]-a[1]).slice(0,20)) console.log(`  ${v.toString().padStart(5)}  ${k}`);
console.log('\ndeep overlaps (>8 units) count:',deep.length);