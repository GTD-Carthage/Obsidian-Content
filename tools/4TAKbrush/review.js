// Build a visual-review bundle for exported 4TAK maps. Geometry flags are
// review prompts only; thin supports, seals, trims and liquid geometry may
// all be intentional.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const files = process.argv.slice(2);
if (!files.length) {
  console.error('usage: node tools/4TAKbrush/review.js <map> [...]');
  process.exit(2);
}

// parse.js also exposes a convenience parse of argv[2].
const { readMap, bbox } = require('./parse');
const renderer = path.join(__dirname, 'exterior.js');
const esc = s => String(s).replace(/[&<>"]/g, c =>
  ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

for (const file of files) {
  const map = readMap(file);
  const candidates = [];
  let analyzedBrushes = 0;

  map[0].brushes.forEach((brush, index) => {
    const box = bbox(brush);
    if (!box || brush.some(side => side.flags?.[0] & 0x30000)) return;
    analyzedBrushes++;

    const dimensions = box.mx.map((v, k) => +(v - box.mn[k]).toFixed(2));
    const minThickness = Math.min(...dimensions);
    const reasons = [];
    if (minThickness < 4) reasons.push('thin (<4)');
    if (dimensions[2] > 512) reasons.push('tall (>512)');
    if (Math.max(...dimensions) / Math.max(0.01, minThickness) > 64)
      reasons.push('high aspect ratio');
    if (!reasons.length) return;

    candidates.push({
      brush: index,
      source: map[0].brushSources?.[index] || 'unattributed',
      dimensions,
      bounds: {
        min: box.mn.map(v => +v.toFixed(2)),
        max: box.mx.map(v => +v.toFixed(2)),
      },
      textures: [...new Set(brush.map(side => side.tex))],
      reasons,
    });
  });

  const base = path.basename(file, path.extname(file));
  const dir = path.dirname(file);
  const imagePath = path.join(dir, `${base}.review.png`);
  const jsonPath = path.join(dir, `${base}.review.json`);
  const htmlPath = path.join(dir, `${base}.review.html`);

  const image = execFileSync(process.execPath, [renderer, file], {
    env: { ...process.env, TAK4_REVIEW: '1' },
    maxBuffer: 64 * 1024 * 1024,
  });
  fs.writeFileSync(imagePath, image);

  const report = {
    map: path.resolve(file),
    worldBrushes: map[0].brushes.length,
    analyzedBrushes,
    candidateCount: candidates.length,
    candidates,
  };
  fs.writeFileSync(jsonPath, JSON.stringify(report, null, 2) + '\n');

  const rows = candidates.map(c => `<tr>
    <td>${c.brush}</td><td>${esc(c.source)}</td>
    <td>${c.dimensions.join(' × ')}</td>
    <td>${c.bounds.min.join(', ')} → ${c.bounds.max.join(', ')}</td>
    <td>${esc(c.reasons.join(', '))}</td>
    <td>${esc(c.textures.join(', '))}</td>
  </tr>`).join('\n');

  fs.writeFileSync(htmlPath, `<!doctype html>
<meta charset="utf-8">
<title>4TAK visual review — ${esc(base)}</title>
<style>
body{font:14px system-ui;margin:2rem;background:#181818;color:#eee}
img{max-width:100%;height:auto;background:#181818}
table{border-collapse:collapse;width:100%;margin-top:1rem}
th,td{border:1px solid #555;padding:.45rem;text-align:left;vertical-align:top}
th{position:sticky;top:0;background:#292929}
code{color:#f9a}
</style>
<h1>4TAK visual review: ${esc(base)}</h1>
<p>${report.worldBrushes} world brushes; ${report.candidateCount} geometry candidates.
Pink highlights thin brushes; orange highlights tall non-sky brushes. These are
review prompts, not automatic defects.</p>
<img src="${esc(path.basename(imagePath))}" alt="Roof, underside and front exterior views">
<h2>Candidates</h2>
<table><thead><tr><th>Brush</th><th>Source</th><th>Size</th><th>Bounds</th><th>Flags</th><th>Textures</th></tr></thead>
<tbody>${rows}</tbody></table>
<p>Full report: <code>${esc(path.basename(jsonPath))}</code></p>
`);

  console.log(`${base}: ${candidates.length} candidates → ${htmlPath}`);
}
