const fs=require('fs'),path=require('path');
const root=process.argv[2];
let out={};
function walk(d){for(const f of fs.readdirSync(d)){const p=path.join(d,f);const st=fs.statSync(p);if(st.isDirectory())walk(p);else if(p.toLowerCase().endsWith('.wal')){const b=fs.readFileSync(p);if(b.length>=100){const flags=b.readInt32LE(88),contents=b.readInt32LE(92),value=b.readInt32LE(96);if(flags||contents||value){const rel=path.relative(root,p).replace(/\\/g,'/');out[rel]=[flags,contents,value];}}}}}
walk(root);
console.log('count',Object.keys(out).length);
for(const k of Object.keys(out).sort()) console.log(k,out[k].join(' '));

