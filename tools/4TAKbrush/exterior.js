// Orthographic inspection sheet: roof, underside, and front elevation.
// Usage: node exterior.js one.map [two.map ...] > sheet.png (binary stdout)
const {readMap,ents,plane,bbox,dot,cross,sub}=require('./parse');
const zlib=require('zlib');
const files=process.argv.slice(2);
const w=Number(process.env.PANEL_WIDTH||480),h=Math.round(w*0.65);
const W=w*3,H=h*files.length;
const rgb=Buffer.alloc((W*3+1)*H,26);
for(let y=0;y<H;y++) rgb[y*(W*3+1)]=0;
const unit=v=>v.map(x=>x/Math.hypot(...v));
function faces(map) {
  const polys=[];
  for(let bi=0;bi<map[0].brushes.length;bi++) {
    const brush=map[0].brushes[bi];
    const sky=brush.some(s=>s.flags?.[1]&4);
    if(sky && process.env.HIDE_SKY) continue;
    const box=bbox(brush,1e-5,1e-5);
    if(!box || brush.some(s=>s.flags?.[0]&0x30000)) continue;
    const dims=box.mx.map((v,k)=>v-box.mn[k]);
    const thin=Math.min(...dims)<4;
    const tall=dims[2]>512;
    const color=sky?[90,170,219]:
      (process.env.TAK4_REVIEW && thin)?[255,65,190]:
      tall?[230,131,78]:[203,205,200];
    for(const s of brush) {
      const {n,d}=plane(s.pts);
      const p=box.vs.filter(q=>Math.abs(dot(n,q)-d)<1e-5);
      if(p.length<3) continue;
      const center=[0,1,2].map(k=>p.reduce((a,q)=>a+q[k],0)/p.length);
      const a=sub(p[0],center),b=cross(n,a);
      const angle=q=>Math.atan2(dot(sub(q,center),b),dot(sub(q,center),a));
      p.sort((x,y)=>angle(x)-angle(y));
      polys.push({p,n,color});
    }
  }
  return polys;
}
function render(polys,row,col,dir) {
  const view=unit(dir),u=unit(cross([0,0,1],view)),v=cross(u,view);
  const tris=[];
  let l=Infinity,r=-Infinity,t=Infinity,b=-Infinity;
  for(const {p,n,color} of polys) {
    if(dot(n,view)<1e-7) continue;
    const vs=p.map(q=>[dot(q,u),dot(q,v),dot(q,view)]);
    for(const [x,y] of vs) {
      l=Math.min(l,x); r=Math.max(r,x); t=Math.min(t,y); b=Math.max(b,y);
    }
    const light=.46+.48*Math.abs(n[2])+.24*n[0]-.07*n[1];
    tris.push({vs,color:color.map(c=>Math.min(255,c*light))});
  }
  const scale=Math.min((w-20)/(r-l),(h-20)/(b-t));
  const depth=new Float64Array(w*h).fill(-Infinity);
  for(const {vs,color} of tris) {
    const pts=vs.map(([x,y,z])=>[(x-(l+r)/2)*scale+w/2,(y-(t+b)/2)*scale+h/2,z]);
    for(let i=2;i<pts.length;i++) {
      const [a,b,c]=[pts[0],pts[i-1],pts[i]];
      const e=sub(b,a),f=sub(c,a),det=e[0]*f[1]-e[1]*f[0];
      if(Math.abs(det)<1e-8) continue;
      const maxX=Math.max(a[0],b[0],c[0]),maxY=Math.max(a[1],b[1],c[1]);
      for(let y=Math.ceil(Math.min(a[1],b[1],c[1]));y<=maxY;y++)
      for(let x=Math.ceil(Math.min(a[0],b[0],c[0]));x<=maxX;x++) {
        const dx=x-a[0],dy=y-a[1];
        const s=(dx*f[1]-dy*f[0])/det,j=(dy*e[0]-dx*e[1])/det;
        if(s<0||j<0||s+j>1) continue;
        const z=a[2]+s*e[2]+j*f[2];
        if(z<depth[y*w+x]) continue;
        depth[y*w+x]=z;
        const edge=Math.min((1-s-j)/Math.hypot(e[0]-f[0],e[1]-f[1]),
          i===2?j/Math.hypot(e[0],e[1]):1,
          i===pts.length-1?s/Math.hypot(f[0],f[1]):1)*Math.abs(det);
        const idx=(row*h+y)*(3*W+1)+1+3*(col*w+x);
        for(let k=0;k<3;k++) rgb[idx+k]=color[k]*(edge<.7?.55:1);
      }
    }
  }
}
files.forEach((file,i)=>{
  const polys=faces(i?readMap(file):ents);
  [[.65,-1,.85],[-.65,-1,-.75],[0,-1,0]].forEach((dir,j)=>render(polys,i,j,dir));
});
function word(n) {
  const buf=Buffer.alloc(4);
  buf.writeUInt32BE(n>>>0);
  return buf;
}
function chunk(type,data) {
  const body=Buffer.concat([Buffer.from(type),data]);
  return Buffer.concat([word(data.length),body,word(zlib.crc32(body))]);
}
const png=Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),
  chunk('IHDR',Buffer.concat([word(W),word(H),Buffer.from([8,2,0,0,0])])),
  chunk('IDAT',zlib.deflateSync(rgb)),chunk('IEND',Buffer.alloc(0))]);
if(process.env.SHEET) require('fs').writeFileSync(process.env.SHEET,png);
else process.stdout.write(png);
