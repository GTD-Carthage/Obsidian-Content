#!/usr/bin/env node
// Build a fixed, walkable gallery with one numbered bay for every selectable
// 4TAK prefab definition. Run from the repository root:
//   node tools/gen_4TAK_showcase.cjs

const fs = require("node:fs");
const path = require("node:path");

const repo = process.cwd();
const fabRoot = path.join(repo, "games", "4TAK", "fabs");
const outDir = path.join(repo, "games", "4TAK", "showcase");
const mapPath = path.join(outDir, "4TAK_prefab_gallery.map");
const catalogPath = path.join(outDir, "catalog.csv");

const COLUMNS = 20;
const CELL = 512;
const BORDER = 256;
const WALL_HEIGHT = 768;
const CEILING_THICKNESS = 64;
const WALL_THICKNESS = 64;
const FLOOR_THICKNESS = 64;
const TEXTURE = "e1u1/metal1_1";
const SIGN_TEXTURE = "e1u1/yellow1_2";
const NUMBER_SEGMENTS = {
  0: "abcdef",
  1: "bc",
  2: "abged",
  3: "abgcd",
  4: "fgbc",
  5: "afgcd",
  6: "afgcde",
  7: "abc",
  8: "abcdefg",
  9: "abfgcd",
};

function listFiles(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const full = path.join(dir, entry.name);
    return entry.isDirectory() ? listFiles(full) : [full];
  });
}

function findMatchingBrace(text, start) {
  let depth = 0;
  let quote = "";
  let lineComment = false;
  let blockComment = false;

  for (let i = start; i < text.length; i++) {
    const c = text[i];
    const next = text[i + 1];
    if (lineComment) {
      if (c === "\n") lineComment = false;
      continue;
    }
    if (blockComment) {
      if (c === "-" && next === "]" && text[i + 2] === "]") {
        blockComment = false;
        i += 2;
      }
      continue;
    }
    if (quote) {
      if (c === "\\") i++;
      else if (c === quote) quote = "";
      continue;
    }
    if (c === "-" && next === "-") {
      if (text[i + 2] === "[" && text[i + 3] === "[") {
        blockComment = true;
        i += 3;
      } else {
        lineComment = true;
        i++;
      }
      continue;
    }
    if (c === '"' || c === "'") {
      quote = c;
      continue;
    }
    if (c === "{") depth++;
    else if (c === "}" && --depth === 0) return i + 1;
  }
  throw new Error(`Unclosed Lua/map block at offset ${start}`);
}

function parseManifest(file) {
  const text = fs.readFileSync(file, "utf8");
  const defs = [];
  const declaration = /PREFABS\.([A-Za-z0-9_]+)\s*=\s*\{/g;
  let match;
  while ((match = declaration.exec(text))) {
    const start = declaration.lastIndex - 1;
    const end = findMatchingBrace(text, start);
    const body = text.slice(start, end);
    const getString = (key) => {
      const field = new RegExp(`\\b${key}\\s*=\\s*["']([^"']*)["']`).exec(body);
      return field?.[1];
    };
    defs.push({
      name: match[1],
      manifest: path.relative(fabRoot, file).replaceAll("\\", "/"),
      category: path.relative(fabRoot, file).split(path.sep)[0],
      file: getString("file"),
      template: getString("template"),
      body,
    });
    declaration.lastIndex = end;
  }
  return defs;
}

function resolveDefinitions(definitions) {
  const byName = new Map(definitions.map((def) => [def.name, def]));
  const resolved = new Map();
  const resolve = (def, visiting = new Set()) => {
    if (resolved.has(def.name)) return resolved.get(def.name);
    if (visiting.has(def.name)) throw new Error(`Template loop at ${def.name}`);
    visiting.add(def.name);

    const parent = def.template ? byName.get(def.template) : null;
    if (def.template && !parent) {
      throw new Error(`${def.name} has unknown template ${def.template}`);
    }
    const base = parent ? resolve(parent, visiting) : {};
    const ownFields = Object.fromEntries(
      Object.entries(def).filter(([_key, value]) => value !== undefined),
    );
    const result = { ...base, ...ownFields };
    result.sourceDefinition = def.file ? def.name : base.sourceDefinition;
    visiting.delete(def.name);
    resolved.set(def.name, result);
    return result;
  };

  return definitions.map((def) => resolve(def));
}

function parseMap(text, fileName) {
  const entities = [];
  let cursor = 0;
  while (cursor < text.length) {
    while (cursor < text.length && /\s/.test(text[cursor])) cursor++;
    if (cursor >= text.length) break;
    if (text.startsWith("//", cursor)) {
      cursor = text.indexOf("\n", cursor);
      if (cursor < 0) break;
      continue;
    }
    if (text[cursor] !== "{") {
      throw new Error(`${fileName}: expected entity block at byte ${cursor}`);
    }
    const end = findMatchingBrace(text, cursor);
    const body = text.slice(cursor + 1, end - 1);
    const keys = {};
    const brushes = [];
    let i = 0;

    while (i < body.length) {
      while (i < body.length && /\s/.test(body[i])) i++;
      if (i >= body.length) break;
      if (body.startsWith("//", i)) {
        i = body.indexOf("\n", i);
        if (i < 0) break;
        continue;
      }
      if (body[i] === "{") {
        const brushEnd = findMatchingBrace(body, i);
        brushes.push(body.slice(i, brushEnd));
        i = brushEnd;
        continue;
      }
      const lineEnd = body.indexOf("\n", i);
      const line = body.slice(i, lineEnd < 0 ? body.length : lineEnd).trim();
      const key = /^"([^"]+)"\s+"(.*)"$/.exec(line);
      if (key) keys[key[1]] = key[2];
      i = lineEnd < 0 ? body.length : lineEnd + 1;
    }
    entities.push({ keys, brushes });
    cursor = end;
  }
  return entities;
}

const NUMBER = "[-+]?(?:\\d+(?:\\.\\d*)?|\\.\\d+)(?:[eE][-+]?\\d+)?";
const POINT_RE = new RegExp(
  `\\(\\s*(${NUMBER})\\s+(${NUMBER})\\s+(${NUMBER})\\s*\\)`,
  "g",
);
const FACE_RE = new RegExp(`^\\s*\\(\\s*${NUMBER}\\s+${NUMBER}\\s+${NUMBER}`);

function brushBounds(brushes, fileName) {
  const min = [Infinity, Infinity, Infinity];
  const max = [-Infinity, -Infinity, -Infinity];
  for (const brush of brushes) {
    for (const line of brush.split(/\r?\n/)) {
      if (!FACE_RE.test(line)) continue;
      for (const point of line.matchAll(POINT_RE)) {
        for (let axis = 0; axis < 3; axis++) {
          const value = Number(point[axis + 1]);
          min[axis] = Math.min(min[axis], value);
          max[axis] = Math.max(max[axis], value);
        }
      }
    }
  }
  if (!Number.isFinite(min[0])) {
    throw new Error(`${fileName}: prefab source has no brush faces`);
  }
  return { min, max, size: max.map((value, i) => value - min[i]) };
}

function repairZeroThicknessBrush(brush) {
  const points = [];
  for (const line of brush.split(/\r?\n/)) {
    if (!FACE_RE.test(line)) continue;
    for (const point of line.matchAll(POINT_RE)) {
      points.push(point.slice(1, 4).map(Number));
    }
  }
  if (!points.length) return null;

  const min = [0, 1, 2].map((axis) => Math.min(...points.map((point) => point[axis])));
  const max = [0, 1, 2].map((axis) => Math.max(...points.map((point) => point[axis])));
  const collapsed = min.map((value, axis) => max[axis] - value < 0.001);
  if (!collapsed.some(Boolean)) return brush;

  // A few source arch maps contain coplanar six-face "brushes". Give these
  // decorative slivers a small volume so the gallery is a valid BSP input.
  for (let axis = 0; axis < 3; axis++) {
    if (!collapsed[axis]) continue;
    min[axis] -= 4;
    max[axis] += 4;
  }
  const firstFace = brush.split(/\r?\n/).find((line) => FACE_RE.test(line));
  const texture = firstFace?.match(/\)\s+([A-Za-z0-9_./?+-]+)\s+\[/)?.[1] ?? TEXTURE;
  return box(min[0], min[1], min[2], max[0], max[1], max[2], texture);
}

function shiftBrush(brush, dx, dy, dz) {
  return brush.split(/\r?\n/).map((line) => {
    if (!FACE_RE.test(line)) return line;
    return line.replace(POINT_RE, (_point, x, y, z) => {
      const fmt = (n) => Number(n.toFixed(5)).toString();
      return `( ${fmt(Number(x) + dx)} ${fmt(Number(y) + dy)} ${fmt(Number(z) + dz)} )`;
    })
      .replace(/\sWALL\s(?=\[)/g, ` ${TEXTURE} `)
      .replace(/\sTRIM\s(?=\[)/g, " e1u1/support1_1 ");
  }).join("\n");
}

function quote(value) {
  return `"${String(value).replaceAll("\\", "\\\\").replaceAll('"', '\\"')}"`;
}

function translatedEntity(entity, slotId, dx, dy, dz) {
  const keys = { ...entity.keys };
  const classname = keys.classname ?? "";
  if (classname.startsWith("info_player_") || classname.startsWith("monster_")) {
    return null;
  }
  const instancePrefix = `gallery_${String(slotId).padStart(3, "0")}`;
  const targetNames = new Set(
    Object.entries(keys)
      .filter(([key, value]) => key === "targetname" && value)
      .map(([_key, value]) => value),
  );

  for (const [key, value] of Object.entries(keys)) {
    if (key === "origin") {
      const parts = value.trim().split(/\s+/).map(Number);
      if (parts.length === 3 && parts.every(Number.isFinite)) {
        keys[key] = parts.map((n, i) => n + [dx, dy, dz][i]).join(" ");
      }
    } else if (key === "targetname" && value) {
      keys[key] = value.includes("__AUTO__")
        ? value.replaceAll("__AUTO__", instancePrefix)
        : `${instancePrefix}_${value}`;
    } else if (["target", "pathtarget", "killtarget", "deathtarget", "movewith"].includes(key)) {
      keys[key] = value
        .split(/\s+/)
        .map((target) => {
          if (target.includes("__AUTO__")) return target.replaceAll("__AUTO__", instancePrefix);
          return targetNames.has(target) ? `${instancePrefix}_${target}` : target;
        })
        .join(" ");
    }
  }

  if (keys.classname === "obsidian_light") {
    keys.classname = "light";
    keys.light ??= "160";
  } else if (keys.classname === "obsidian_spot" || keys.classname === "obsidian_secret") {
    return null;
  }

  const lines = ["{"];
  for (const [key, value] of Object.entries(keys)) {
    lines.push(`${quote(key)} ${quote(value)}`);
  }
  for (const brush of entity.brushes) lines.push(shiftBrush(brush, dx, dy, dz));
  lines.push("}");
  return lines.join("\n");
}

function face(a, b, c, texture, u, v) {
  const p = (point) => `( ${point.join(" ")} )`;
  return `${p(a)} ${p(b)} ${p(c)} ${texture} [ ${u} ] [ ${v} ] 0 1 1 0 0 0`;
}

function box(x1, y1, z1, x2, y2, z2, texture = TEXTURE) {
  const wallU = "1 0 0 0";
  const wallV = "0 0 -1 0";
  const flatU = "1 0 0 0";
  const flatV = "0 -1 0 0";
  return `{
${face([x1, y1, z2], [x1, y2, z2], [x2, y1, z2], texture, flatU, flatV)}
${face([x1, y1, z1], [x2, y1, z1], [x1, y2, z1], texture, flatU, flatV)}
${face([x1, y1, z1], [x1, y1, z2], [x2, y1, z1], texture, wallU, wallV)}
${face([x1, y2, z1], [x2, y2, z1], [x1, y2, z2], texture, wallU, wallV)}
${face([x1, y1, z1], [x1, y2, z1], [x1, y1, z2], texture, "0 1 0 0", wallV)}
${face([x2, y1, z1], [x2, y1, z2], [x2, y2, z1], texture, "0 1 0 0", wallV)}
}`;
}

function addNumber(worldBrushes, text, x, y, z) {
  const digitWidth = 20;
  const digitHeight = 36;
  const segment = 4;
  const depth = 8;
  const gap = 4;
  const totalWidth = text.length * digitWidth + (text.length - 1) * gap;
  worldBrushes.push(box(x - 6, y, z - 6, x + totalWidth + 6, y + depth + 2, z + digitHeight + 6, TEXTURE));
  for (let index = 0; index < text.length; index++) {
    const offsetX = x + index * (digitWidth + gap);
    const parts = {
      a: [offsetX + segment, z + digitHeight - segment, offsetX + digitWidth - segment, z + digitHeight],
      g: [offsetX + segment, z + digitHeight / 2 - segment / 2, offsetX + digitWidth - segment, z + digitHeight / 2 + segment / 2],
      d: [offsetX + segment, z, offsetX + digitWidth - segment, z + segment],
      f: [offsetX, z + digitHeight / 2, offsetX + segment, z + digitHeight - segment],
      b: [offsetX + digitWidth - segment, z + digitHeight / 2, offsetX + digitWidth, z + digitHeight - segment],
      e: [offsetX, z + segment, offsetX + segment, z + digitHeight / 2],
      c: [offsetX + digitWidth - segment, z + segment, offsetX + digitWidth, z + digitHeight / 2],
    };
    for (const name of NUMBER_SEGMENTS[text[index]]) {
      const [x1, z1, x2, z2] = parts[name];
      worldBrushes.push(box(x1, y + 1, z1, x2, y + depth + 1, z2, SIGN_TEXTURE));
    }
  }
}

function pointEntity(classname, x, y, z, keys = {}) {
  const lines = ["{", `"classname" "${classname}"`];
  for (const [key, value] of Object.entries({ ...keys, origin: `${x} ${y} ${z}` })) {
    lines.push(`${quote(key)} ${quote(value)}`);
  }
  lines.push("}");
  return lines.join("\n");
}

function csvCell(value) {
  return `"${String(value ?? "").replaceAll('"', '""')}"`;
}

function main() {
  const manifests = listFiles(fabRoot).filter((file) => file.endsWith(".lua"));
  const manifestDefinitions = resolveDefinitions(manifests.flatMap(parseManifest));
  const definitions = [...manifestDefinitions, {
    name: "TAK4_Generated_Freight_Elevator",
    category: "machinery",
    manifest: "scripts/machinery_4TAK.lua",
    file: "architecture/freight.map",
    sourceDefinition: "TAK4_MACHINERY.elevator",
    extra: true,
  }]
    .sort((a, b) =>
      a.category < b.category ? -1
        : a.category > b.category ? 1
          : a.name < b.name ? -1
            : a.name > b.name ? 1
              : 0,
    );
  if (definitions.length === 0) throw new Error("No 4TAK prefab definitions found");

  const sourceMaps = new Map();
  let repairedBrushes = 0;
  for (const def of definitions) {
    if (!def.file) throw new Error(`${def.name} does not resolve to a source map`);
    const sourcePath = path.join(fabRoot, def.file);
    if (!fs.existsSync(sourcePath)) throw new Error(`${def.name} map missing: ${def.file}`);
    if (!sourceMaps.has(def.file)) {
      const entities = parseMap(fs.readFileSync(sourcePath, "utf8"), def.file);
      let repairedInSource = 0;
      for (const entity of entities) {
        entity.brushes = entity.brushes.map((brush) => {
          const fixed = repairZeroThicknessBrush(brush);
          if (fixed !== brush) repairedInSource++;
          return fixed;
        });
        entity.brushes = entity.brushes.filter(Boolean);
      }
      repairedBrushes += repairedInSource;
      const brushes = entities.flatMap((entity) => entity.brushes);
      sourceMaps.set(def.file, {
        entities,
        bounds: brushBounds(brushes, def.file),
        repaired: repairedInSource,
      });
    }
  }

  const columns = Math.min(COLUMNS, definitions.length);
  const rows = Math.ceil(definitions.length / columns);
  const areaWidth = columns * CELL;
  const areaHeight = rows * CELL;
  const minX = 0;
  const minY = 0;
  const maxX = areaWidth + BORDER * 2;
  const maxY = areaHeight + BORDER * 2;
  if (Math.max(maxX, maxY, WALL_HEIGHT + CEILING_THICKNESS) >= 32768) {
    throw new Error("Gallery exceeds q2tools-220's documented coordinate range");
  }

  const worldBrushes = [
    box(minX, minY, -FLOOR_THICKNESS, maxX, maxY, 0),
    box(minX, minY, 0, maxX, minY + WALL_THICKNESS, WALL_HEIGHT),
    box(minX, maxY - WALL_THICKNESS, 0, maxX, maxY, WALL_HEIGHT),
    box(minX, minY + WALL_THICKNESS, 0, minX + WALL_THICKNESS, maxY - WALL_THICKNESS, WALL_HEIGHT),
    box(maxX - WALL_THICKNESS, minY + WALL_THICKNESS, 0, maxX, maxY - WALL_THICKNESS, WALL_HEIGHT),
    box(minX, minY, WALL_HEIGHT, maxX, maxY, WALL_HEIGHT + CEILING_THICKNESS),
  ];
  const copiedEntities = [];
  const catalogRows = [];
  let importedSourceBrushes = 0;

  definitions.forEach((def, index) => {
    const id = index + 1;
    const slotX = BORDER + (index % columns) * CELL;
    const slotY = BORDER + Math.floor(index / columns) * CELL;
    const { entities, bounds, repaired } = sourceMaps.get(def.file);
    if (bounds.size[0] > CELL - 64 || bounds.size[1] > CELL - 64) {
      throw new Error(`${def.name} does not fit its ${CELL}-unit bay (${bounds.size.join("x")})`);
    }
    const dx = slotX + (CELL - bounds.size[0]) / 2 - bounds.min[0];
    const dy = slotY + (CELL - bounds.size[1]) / 2 - bounds.min[1];
    const dz = -bounds.min[2];
    let localBrushes = 0;
    let localEntities = [];

    for (const entity of entities) {
      if (entity.keys.classname === "worldspawn") {
        const shifted = entity.brushes.map((brush) => shiftBrush(brush, dx, dy, dz));
        worldBrushes.push(...shifted);
        localBrushes += shifted.length;
      } else {
        const translated = translatedEntity(entity, id, dx, dy, dz);
        if (!translated) continue;
        localEntities.push(translated);
        localBrushes += entity.brushes.length;
      }
    }
    importedSourceBrushes += localBrushes;

    const labelWidth = 3 * 20 + 2 * 4;
    const labelX = slotX + (CELL - labelWidth) / 2;
    const labelY = slotY + 16;
    addNumber(worldBrushes, String(id).padStart(3, "0"), labelX, labelY, 48);
    copiedEntities.push(...localEntities);
    copiedEntities.push(pointEntity("info_null", slotX + CELL / 2, slotY + CELL / 2, 8, {
      targetname: `gallery_${String(id).padStart(3, "0")}_${def.name}`,
    }));

    catalogRows.push([
      String(id).padStart(3, "0"),
      def.name,
      def.category,
      def.manifest,
      def.file,
      def.sourceDefinition ?? "",
      `${Math.round(slotX)},${Math.round(slotY)},${Math.round(CELL)}`,
      [
        def.extra
          ? "parametric freight elevator source reference; not a PREFABS manifest definition"
          : def.sourceDefinition !== def.name ? "inherited source geometry; manifest variant" : "direct source geometry",
        repaired ? `${repaired} zero-thickness source brush(es) thickened 8u` : "",
      ].filter(Boolean).join("; "),
    ]);
  });

  // Evenly spaced point lights keep the sealed hall legible without a global
  // ambient wash. A baked RAD pass remains optional when inspecting the map.
  const lightCols = Math.ceil(columns / 4);
  const lightRows = Math.ceil(rows / 4);
  for (let row = 0; row < lightRows; row++) {
    for (let col = 0; col < lightCols; col++) {
      const x = BORDER + Math.min(columns - 0.5, col * 4 + 2) * CELL;
      const y = BORDER + Math.min(rows - 0.5, row * 4 + 2) * CELL;
      copiedEntities.push(pointEntity("light", x, y, WALL_HEIGHT - 96, {
        light: "3000",
        "_color": "0.78 0.84 1.0",
      }));
    }
  }

  copiedEntities.push(
    pointEntity("info_player_start", 128, 128, 24, { angle: "90" }),
    pointEntity("info_player_coop", 176, 128, 24, { angle: "90" }),
    pointEntity("info_player_coop", 128, 176, 24, { angle: "90" }),
    pointEntity("info_player_coop", 176, 176, 24, { angle: "90" }),
  );

  const world = [
    "{",
    '"classname" "worldspawn"',
    '"mapversion" "220"',
    '"message" "4TAK Prefab Gallery"',
    ...worldBrushes,
    "}",
  ].join("\n");
  fs.mkdirSync(outDir, { recursive: true });
  fs.writeFileSync(mapPath, `${world}\n${copiedEntities.join("\n")}\n`, "utf8");
  const csv = [
    ["id", "prefab", "category", "manifest", "source_map", "geometry_from", "bay_xy_cell", "notes"].join(","),
    ...catalogRows.map((row) => row.map(csvCell).join(",")),
  ].join("\n");
  fs.writeFileSync(catalogPath, `${csv}\n`, "utf8");

  console.log(`wrote ${path.relative(repo, mapPath)}`);
  console.log(`wrote ${path.relative(repo, catalogPath)}`);
  console.log(`selectable manifest definitions: ${manifestDefinitions.length}`);
  console.log(`additional machinery examples: ${definitions.length - manifestDefinitions.length}`);
  console.log(`numbered gallery bays: ${definitions.length}`);
  console.log(`unique source maps: ${sourceMaps.size}`);
  console.log(`imported prefab brushes: ${importedSourceBrushes}`);
  console.log(`repaired zero-thickness source brushes: ${repairedBrushes}`);
  console.log(`gallery footprint: ${maxX} x ${maxY} x ${WALL_HEIGHT + CEILING_THICKNESS}`);
}

main();
