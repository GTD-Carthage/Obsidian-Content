const {ents}=require('./parse.js');
const W=ents.find(e=>e.keys.classname==='worldspawn');
let mn=[1e9,1e9,1e9],mx=[-1e9,-1e9,-1e9];
for(const sides of W.brushes){
  for(const s of sides){
    for(const p of s.pts){
      for(let i=0;i<3;i++){mn[i]=Math.min(mn[i],p[i]);mx[i]=Math.max(mx[i],p[i]);}
    }
  }
}
console.log('file:',process.argv[2]);
console.log('brushes:',W.brushes.length);
console.log('bounds min:',mn.map(x=>Math.round(x)));
console.log('bounds max:',mx.map(x=>Math.round(x)));
console.log('span:',mx.map((v,i)=>Math.round(v-mn[i])));
console.log('x seeds:',Math.round((mx[0]-mn[0])/128),' y seeds:',Math.round((mx[1]-mn[1])/128),' z seeds:',Math.round((mx[2]-mn[2])/128));