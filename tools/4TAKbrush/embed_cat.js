const {ents,bbox}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
const N=W.brushes.length;
const B=new Array(N);
for(let i=0;i<N;i++){ B[i]=bbox(W.brushes[i]); }

const EPS=0.5;
const pairs={};
const zrel={}; // how the inner sits relative to outer in z
let contained=0;
for(let i=0;i<N;i++){
  const a=B[i]; if(!a) continue;
  for(let j=0;j<N;j++){
    if(i===j) continue;
    const b=B[j]; if(!b) continue;
    if(a.mn[0]>=b.mn[0]-EPS && a.mx[0]<=b.mx[0]+EPS &&
       a.mn[1]>=b.mn[1]-EPS && a.mx[1]<=b.mx[1]+EPS &&
       a.mn[2]>=b.mn[2]-EPS && a.mx[2]<=b.mx[2]+EPS){
      contained++;
      const it=(W.brushes[i][0].tex||'').replace(/^.*\//,'');
      const ot=(W.brushes[j][0].tex||'').replace(/^.*\//,'');
      const key=it+' -> '+ot;
      pairs[key]=(pairs[key]||0)+1;
      // classify z relationship: inner top vs outer bottom
      // a is inside b. is a's top near b's bottom (hanging below)? or a's bottom near b's bottom (embedded at bottom)?
      const aBot=a.mn[2], aTop=a.mx[2], bBot=b.mn[2], bTop=b.mx[2];
      let rel;
      if(Math.abs(aBot-bBot)<1) rel='inner-bottom==outer-bottom (flush bottom, embedded upward)';
      else if(Math.abs(aTop-bTop)<1) rel='inner-top==outer-top (flush top, embedded downward)';
      else if(aBot>bBot-1 && aTop<bTop+1) rel='strictly inside';
      else rel='other';
      zrel[rel]=(zrel[rel]||0)+1;
      break;
    }
  }
}
console.log('contained:',contained);
console.log('\nby (inner -> outer) texture:');
for(const k of Object.keys(pairs).sort((a,b)=>pairs[b]-pairs[a])) console.log('  '+pairs[k]+'  '+k);
console.log('\nby z-relationship:');
for(const k of Object.keys(zrel).sort((a,b)=>zrel[b]-zrel[a])) console.log('  '+zrel[k]+'  '+k);