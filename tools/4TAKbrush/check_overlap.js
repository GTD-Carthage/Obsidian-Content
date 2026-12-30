// Valve 220 convex solids. Clip each face to the other brush's half-spaces.
const {ents, readMap, plane, bbox, cross, sub, dot} = require('./parse');
const eps = 1e-6;
const axes = [0,1,2];
const add = (a,b,s) => a.map((v,i) => v+s*b[i]);
const same = (a,b) => Math.abs(a.d-b.d)<eps && Math.hypot(...sub(a.n,b.n))<1e-9;
function clip(poly, {n,d}) {
  const out = [];
  for (let i=0;i<poly.length;i++) {
    const a=poly[i], b=poly[(i+1)%poly.length];
    const u=dot(n,a)-d, v=dot(n,b)-d;
    if (u<=eps) out.push(a);
    if ((u>eps && v < -eps) || (v>eps && u < -eps))
      out.push(add(a,sub(b,a),u/(u-v)));
  }
  return out;
}
function area(poly,n) {
  let sum=0;
  for(let i=2;i<poly.length;i++)
    sum+=dot(n,cross(sub(poly[i-1],poly[0]),sub(poly[i],poly[0])));
  return Math.abs(sum)/2;
}
function solid(sides,id) {
  const box=bbox(sides,eps,eps);
  if (!box) throw Error(`invalid brush ${id}`);
  const faces=sides.map(s=>{
    const p=plane(s.pts);
    const vs=box.vs.filter(v=>Math.abs(dot(v,p.n)-p.d)<eps);
    if (vs.length<3) return {...p,poly:[],area:0};
    const center=vs.reduce((c,v)=>add(c,v,1/vs.length),[0,0,0]);
    const x=sub(vs[0],center), y=cross(p.n,x);
    const angle=v=>Math.atan2(dot(sub(v,center),y),dot(sub(v,center),x));
    vs.sort((a,b)=>angle(a)-angle(b));
    return {...p,tex:s.tex,poly:vs,area:area(vs,p.n)};
  });
  return {...box,id,faces};
}
function intersection(a,b) {
  const faces=[];
  let volume=0;
  const origin=a.mn.map((x,i)=>Math.max(x,b.mn[i]));
  for(const [src,other] of [[a,b],[b,a]]) for(const f of src.faces) {
    const match=other.faces.find(g=>same(f,g));
    if(match && src===b) continue;
    const poly=other.faces.reduce(clip,f.poly);
    const size=area(poly,f.n);
    volume+=size*(f.d-dot(origin,f.n))/3;
    if(match && size>eps) {
      const count=[f,match].filter(g=>Math.abs(g.area-size)<eps).length;
      faces.push({type:['partial','contained','duplicate'][count],area:size,
                  textures:[f.tex,match.tex],point:poly[0]});
    }
  }
  return {volume,faces,origin};
}
function audit(map) {
  const solids=[];
  map.forEach(({keys,brushes},e)=>{
    if (keys.classname!=='worldspawn' &&
        !(keys.classname==='func_wall' && !Number(keys.spawnflags||0) && !keys.movewith)) return;
    brushes.forEach((s,i)=>{
      if(s.some(f=>(f.flags?.[0] & 0x30038)) ||
         s.every(f=>(f.flags?.[1]&128) || /^(?:.*\/)?(?:trigger|clip|monsterclip|playerclip|origin)$/i.test(f.tex))) return;
      solids.push(solid(s,`${keys.classname}:${e}:${i}`));
    });
  });
  solids.sort((a,b)=>a.mn[0]-b.mn[0]);
  const issues=[];
  for(let i=0;i<solids.length;i++) {
    const a=solids[i];
    for(let j=i+1;j<solids.length && solids[j].mn[0]<a.mx[0]-eps;j++) {
      const b=solids[j];
      if(axes.some(k=>a.mx[k]<=b.mn[k]+eps || b.mx[k]<=a.mn[k]+eps)) continue;
      const hit=intersection(a,b);
      if(hit.volume>eps || hit.faces.length)
        issues.push({a:a.id,b:b.id,...hit});
    }
  }
  return issues;
}
for(const [i,path] of process.argv.slice(2).entries()) {
  const hits=audit(i?readMap(path):ents);
  const counts={pairs:hits.length,partial:0,contained:0,duplicate:0};
  for(const h of hits) for(const f of h.faces) counts[f.type]++;
  console.log(path,JSON.stringify(counts));
  if(hits.length) process.exitCode=1;
  for(const h of hits.slice(0,Number(process.env.OVERLAP_LIMIT??5))) console.log(JSON.stringify(h));
}
