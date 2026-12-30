const fs=require('fs');
function readMap(path) {
const text=fs.readFileSync(path,'utf8');
const re=/\/\/[^\n]*|"[^"]*"|[{}()\[\]]|[^\s{}()\[\]"]+/g;
let toks=[],m;while((m=re.exec(text))){
 if(m[0].startsWith('//')){
  const comment=m[0].slice(2).trimStart();
  if(comment.toLowerCase().startsWith('tak4-source:'))
   toks.push('@TAK4_SOURCE:'+comment.slice('tak4-source:'.length).trim());
 }else toks.push(m[0]);
}
let pos=0;const nxt=()=>toks[pos++];const num=()=>parseFloat(nxt());
const ents=[];
while(pos<toks.length){let t=nxt();if(t!=='{')break;let keys={},brushes=[],brushSources=[],pendingSource=null;
 while(true){t=nxt();if(t==='}')break;
  if(typeof t==='string'&&t.startsWith('@TAK4_SOURCE:')){pendingSource=t.slice(13);continue;}
  if(t==='{'){let sides=[];
   const brushSource=pendingSource;pendingSource=null;
   while(true){t=nxt();if(t==='}')break;if(t!=='(')throw new Error('expected ( got '+t);
    let pts=[];for(let p=0;p<3;p++){let x=num(),y=num(),z=num();let r=nxt();if(r!==')')throw new Error(') '+r);if(p<2){let lp=nxt();if(lp!=='(')throw new Error('( '+lp);}pts.push([x,y,z]);}
    let tex=nxt();let uv=null;if(toks[pos]==='['){nxt();let u=[num(),num(),num(),num()];nxt();nxt();let v=[num(),num(),num(),num()];nxt();let rot=num(),su=num(),sv=num();uv={u,v,rot,su,sv};}
    let flags=null;let save=pos;if(pos+2<toks.length&&/^-?\d+(\.\d+)?$/.test(toks[pos])&&/^-?\d+(\.\d+)?$/.test(toks[pos+1])&&/^-?\d+(\.\d+)?$/.test(toks[pos+2])){flags=[parseInt(toks[pos]),parseInt(toks[pos+1]),parseInt(toks[pos+2])];pos+=3;}else pos=save;
    sides.push({pts,tex,uv,flags});}
   brushes.push(sides);brushSources.push(brushSource);
  }else{let v=nxt();const s=x=>x.startsWith('"')?x.slice(1,-1):x;keys[s(t)]=s(v);}}
 ents.push({keys,brushes,brushSources});}
return ents;
}
const ents=readMap(process.argv[2]);
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
function plane(pts){let n=cross(sub(pts[0],pts[1]),sub(pts[2],pts[1]));let l=Math.hypot(...n);if(l<1e-9)return null;let nn=n.map(x=>x/l);return {n:nn,d:dot(nn,pts[0])};}
function bbox(sides,insideTolerance=0.05,vertexTolerance=0.02){const planes=sides.map(s=>plane(s.pts)).filter(Boolean),vs=[],n=planes.length;
 for(let i=0;i<n;i++)for(let j=i+1;j<n;j++)for(let k=j+1;k<n;k++){let a=planes[i],b=planes[j],c=planes[k];let c23=cross(b.n,c.n),c31=cross(c.n,a.n),c12=cross(a.n,b.n);let det=dot(a.n,c23);if(Math.abs(det)<1e-7)continue;let p=[0,1,2].map(t=>(a.d*c23[t]+b.d*c31[t]+c.d*c12[t])/det);if(planes.every(pl=>dot(pl.n,p)-pl.d<=insideTolerance)){if(!vs.some(q=>q.every((x,t)=>Math.abs(x-p[t])<vertexTolerance)))vs.push(p);}}
 if(!vs.length)return null;let mn=[1e9,1e9,1e9],mx=[-1e9,-1e9,-1e9];for(const v of vs)for(let t=0;t<3;t++){mn[t]=Math.min(mn[t],v[t]);mx[t]=Math.max(mx[t],v[t]);}return{mn,mx,vs};}
module.exports={ents,readMap,plane,bbox,cross,sub,dot};
