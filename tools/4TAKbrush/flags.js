const fs=require('fs'); const lines=fs.readFileSync(process.argv[2],'utf8').split(/\r?\n/);
let b=-1, cur=null; const info=[];
for(let i=0;i<lines.length;i++){const L=lines[i].trim(); if(L==='// brush'){b++; cur={i:b,line:i+1,sides:0,flags:{},tex:new Set()}; continue;} if(!cur) continue; if(L.startsWith('(')){cur.sides++; const m=L.match(/\)\s+(\S+)\s+\[[^\]]*\]\s+\[[^\]]*\]\s+\S+\s+\S+\s+\S+(?:\s+(-?\d+)\s+(-?\d+)\s+(-?\d+))?$/); if(m){cur.tex.add(m[1]); const f=(m[2]||'0')+' '+(m[3]||'0')+' '+(m[4]||'0'); cur.flags[f]=(cur.flags[f]||0)+1;} } else if(L==='}'){ if(cur.sides>0) info.push(cur); cur=null; } }
let counts={}; for(const x of info){const keys=Object.keys(x.flags); const k=keys.length===1?'single':'MIXED '+keys.sort().join(' / '); counts[k]=(counts[k]||0)+1;}
console.log('flag patterns',counts);
const mixed=info.filter(x=>Object.keys(x.flags).length>1); console.log('MIXED first 20');
for(const x of mixed.slice(0,20)) console.log('brush',x.i,'line',x.line,'sides',x.sides,'flags',x.flags,'tex',[...x.tex]);
console.log('mixed brush indices first/last',mixed[0]?.i,mixed[mixed.length-1]?.i,'count',mixed.length);
