const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const N=W.brushes.length;
const B=new Array(N);
for(let i=0;i<N;i++){ B[i]=bbox(W.brushes[i]); }

// embedded = brush A fully contained within brush B (with small tolerance)
const EPS=0.5;
let contained=0;
const examples=[];
for(let i=0;i<N;i++){
  const a=B[i]; if(!a) continue;
  for(let j=0;j<N;j++){
    if(i===j) continue;
    const b=B[j]; if(!b) continue;
    if(a.mn[0]>=b.mn[0]-EPS && a.mx[0]<=b.mx[0]+EPS &&
       a.mn[1]>=b.mn[1]-EPS && a.mx[1]<=b.mx[1]+EPS &&
       a.mn[2]>=b.mn[2]-EPS && a.mx[2]<=b.mx[2]+EPS){
      // A is inside B
      contained++;
      if(examples.length<10) examples.push([i,j,
        a.mn.map(x=>+x.toFixed(1)),a.mx.map(x=>+x.toFixed(1)),
        b.mn.map(x=>+x.toFixed(1)),b.mx.map(x=>+x.toFixed(1)),
        (W.brushes[i][0].tex||'').replace(/^.*\//,''),
        (W.brushes[j][0].tex||'').replace(/^.*\//,'')]);
      break;
    }
  }
}
console.log('world brushes:',N);
console.log('fully-contained (embedded) brushes:',contained);
console.log('examples (inner | outer):');
for(const e of examples) console.log(e.join(' | '));