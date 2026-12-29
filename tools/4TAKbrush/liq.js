const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
let liq=[];
for(let i=0;i<W.brushes.length;i++){
  const b=bbox(W.brushes[i]); if(!b)continue;
  const s=W.brushes[i][0]; const f=s.flags;
  if(f && (f[0]&(8|16|32))) liq.push([i,b.mn.map(x=>+x.toFixed(0)),b.mx.map(x=>+x.toFixed(0)),f.join(' '),s.tex]);
}
console.log('liquid brushes',liq.length);
for(const l of liq) console.log(...l);
