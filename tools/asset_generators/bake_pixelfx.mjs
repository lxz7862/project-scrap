/**
 * Bakes Patch PixelFx presets into transparent PROJECT SCRAP sprite sheets.
 * Run: node tools/asset_generators/bake_pixelfx.mjs [path/to/pixelfx]
 */
import { execFileSync } from "node:child_process";
import { mkdir, writeFile } from "node:fs/promises";
import { join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { industrialEffects } from "./industrial_pixelfx.mjs";
import { sectorEffects } from "./sector_pixelfx.mjs";

const project = fileURLToPath(new URL("../../", import.meta.url));
const checkout = resolve(process.argv[2] ?? join(project, ".local/pixelfx"));
const assets = join(project, "assets/effects/pixelfx");
const preview = join(project, ".local/pixelfx-preview");
const revision = "5294518ce7c72e48b6100a744596e0acf57f2826";
const currentRevision = execFileSync("git", ["-C", checkout, "rev-parse", "HEAD"], { encoding: "utf8" }).trim();
if (currentRevision !== revision) {
  throw new Error(`Expected PixelFx ${revision}, found ${currentRevision}`);
}
const { loadEffect, renderFrames, spriteSheet, contactSheet } = await import(
  pathToFileURL(join(checkout, "tools/lib/fxlib.mjs")).href
);
const { hex } = await import(pathToFileURL(join(checkout, "src/core/color.js")).href);
const industrial = { ...industrialEffects(hex), ...sectorEffects(hex) };

const cyan = ["#102b37", "#174955", "#1d7476", "#219b9c", "#53d0c2", "#7aedda", "#a7f9e6", "#d5fff4", "#f4fff1"];
const heat = ["#191823", "#4c2731", "#8e3f3b", "#c65a3e", "#f28649", "#ffb160", "#ffd690", "#ffebbe", "#fff7df"];
const ruby = ["#342437", "#633149", "#9a4054", "#c2586b", "#f06d79", "#ffa196", "#ffc1aa", "#ffe3cb", "#fff0db"];
const slate = ["#16212c", "#26313d", "#354752", "#52616b", "#788381", "#a1aba1", "#c8cdc0"];

const frost = ["#121e3a", "#203857", "#225e84", "#278da9", "#52bfd2", "#83e2ed", "#b5f5fa", "#dffbff", "#ffffff"];
const prism = ["#1a1638", "#36305c", "#5a458e", "#805cb6", "#9886ec", "#78bbfa", "#9ee5ff", "#d7f8ff", "#ffffff"];

function muzzle(style, palette, life) {
  return { source: "scrap/muzzle", palette, seed: 3, light: .12, offset: [0, 0],
    crop: [-20, -13, 40, 13], scale: 1, life, front: true, extra: { style },
    sourceFrames: [0, 1, 2, 3, 4, 6, 8, 10, 12, 14] };
}

function munition(style, palette) {
  return { source: "scrap/round", palette, seed: 3, light: .12, offset: [0, 0],
    crop: [-25, -12, 12, 12], scale: 1, life: .25, front: false, extra: { style },
    sourceFrames: [0, 2, 4, 6, 8, 10, 12, 14], loop: true };
}

function strike(palette, scale) {
  return { source: "impacts/hit-spark", palette, seed: 4, light: .16,
    offset: [0, -20], crop: [-14, -21, 51, 23], scale, life: .18, front: true,
    sourceFrames: [0, 1, 2, 3, 4, 6, 8, 11, 15, 23], extra: { aim: -.12 } };
}

const neutral = ["#242424", "#454545", "#767676", "#929292", "#b4b4b4", "#d8d8d8", "#e5e5e5", "#f6f6f6", "#ffffff"];
const floorVolume = [-36, -100, 36, 6];

function sectorClip(source, palette, crop, life, { loop = false, front = true, style } = {}) {
  const id = "scrap/" + source;
  const lastFrame = Math.round(industrial[id].meta.duration * 60) - 1;
  const sourceFrames = Array.from({ length: 12 }, (_, i) => Math.round(lastFrame * i / 11));
  return { source: id, palette, crop, life, loop, front, sourceFrames,
    offset: [0, 0], scale: 1, seed: 4, light: .1, extra: { style } };
}

// crop is [left, top, right, bottom] relative to the gameplay pivot. sourceFrames
// chooses keys from the original 60 fps effect. Gameplay life supplies the cadence.
const effects = {
  pulse_flash: {
    source: "projectiles/muzzle-pistol", palette: cyan, seed: 3, light: .19,
    offset: [0, -26], crop: [-11, -16, 37, 16], scale: .75, life: .13, front: true,
    sourceFrames: [0, 1, 2, 3, 5, 8, 12, 20],
    extra: { smoke: slate, brass: cyan.slice(1, 5) },
  },
  cannon_flash: {
    source: "projectiles/muzzle-shotgun", palette: heat, seed: 8, light: .27,
    offset: [0, -26], crop: [-12, -22, 37, 23], scale: .85, life: .2, front: true,
    sourceFrames: [0, 1, 2, 6, 8, 11, 14, 17, 21, 26, 32, 42],
    extra: { smoke: slate },
  },
  slash: {
    source: "melee/sword-slash", palette: cyan, seed: 2, light: .18,
    offset: [0, -29], crop: [-6, -40, 83, 35], scale: .89, life: .23, front: true,
    sourceFrames: [3, 5, 7, 8, 10, 12, 14, 17, 21, 26, 33, 42], extra: { radius: 40, sparks: cyan.slice(3, 7).reverse() },
  },
  enemy_slash: {
    source: "melee/sword-slash", palette: ruby, seed: 7, light: .13,
    offset: [0, -29], crop: [-6, -38, 79, 36], scale: .77, life: .19, front: true,
    sourceFrames: [3, 5, 7, 9, 11, 14, 17, 21, 27, 34], extra: { radius: 36, sparks: ruby.slice(3, 7).reverse() },
  },
  impact: {
    source: "impacts/hit-spark", palette: heat, seed: 4, light: .20,
    offset: [0, -20], crop: [-14, -21, 51, 23], scale: .65, life: .17, front: true,
    sourceFrames: [0, 1, 2, 3, 4, 6, 8, 11, 15, 23], extra: { aim: -.12 },
  },
  blast: {
    source: "explosions/plasma-explosion", palette: heat, seed: 7, light: .19,
    offset: [0, 0], crop: [-64, -57, 64, 59], scale: .62, life: .37, front: false,
    sourceFrames: [0, 1, 2, 4, 6, 9, 12, 15, 19, 24, 30, 38, 47, 57, 68, 83],
    extra: { accent: heat.slice(1, 6) },
  },
  wreck: {
    source: "explosions/small-explosion", palette: heat, seed: 18, light: .23,
    offset: [0, 0], crop: [-102, -111, 102, 28], scale: .56, life: .73, front: false,
    sourceFrames: [0, 2, 4, 6, 8, 11, 14, 18, 23, 29, 36, 44, 53, 64, 77, 93, 113, 138],
    extra: { stone: "#414d56", size: .77 },
  },
  guard: {
    source: "impacts/parry", palette: cyan, seed: 3, light: .16,
    offset: [0, -30], crop: [-57, -42, 57, 44], scale: .58, life: .29, front: true,
    sourceFrames: [0, 1, 3, 5, 7, 9, 12, 15, 18, 22, 31, 43, 60],
  },
  collect: {
    source: "pickups/collect-burst", palette: cyan, seed: 12, light: .21,
    offset: [0, -30], crop: [-48, -51, 48, 38], scale: .61, life: .49, front: true,
    sourceFrames: [0, 2, 4, 7, 10, 14, 19, 24, 30, 36, 43, 50, 59, 68, 78],
  },
  slag_jet: sectorClip("pressurized-vent", heat, floorVolume, 1.05, { loop: true, style: "slag" }),
  arc_discharge: sectorClip("conductors", cyan, floorVolume, .75, { loop: true, style: "pylon" }),
  live_rail_arc: sectorClip("conductors", cyan, floorVolume, .75, { loop: true, style: "rail" }),
  cryo_plume: sectorClip("pressurized-vent", frost, floorVolume, 1.05, { loop: true, style: "coolant" }),
  cryo_floor_burst: sectorClip("pressurized-vent", frost, floorVolume, .32, { style: "floor-burst" }),
  jump_burst: {
    source: "scrap/hydraulic-launch", palette: cyan, seed: 4, light: .08,
    offset: [0, 0], crop: [-31, -50, 31, 5], scale: 1, life: .34, front: false,
    sourceFrames: [0, 1, 2, 3, 4, 6, 8, 10, 12, 15, 18, 21],
  },
  pad_ready: {
    source: "scrap/pad-ready", palette: cyan, seed: 4, light: 0,
    offset: [0, 0], crop: [-25, -10, 25, 6], scale: 1, life: 1.2, front: false,
    sourceFrames: [0, 9, 18, 27, 36, 45, 54, 63], loop: true,
  },
  updraft_flow: {
    source: "scrap/vent-flow", palette: cyan, seed: 4, light: 0,
    offset: [0, 0], crop: [-44, -184, 44, 5], scale: 1, life: 1.5, front: false,
    sourceFrames: [0, 7, 15, 22, 30, 37, 45, 52, 60, 67, 75, 82], loop: true,
  },
  warp_flash: sectorClip("transfer-scan", cyan, [-32, -87, 32, 8], .50),
  spawn_portal: sectorClip("transfer-scan", heat, [-29, -67, 29, 8], .54, { front: false, style: "spawn" }),
  boss_slam: sectorClip("deck-impact", heat, [-135, -44, 135, 8], .56),
  boss_open: sectorClip("heat-exchangers", frost, [-42, -64, 42, 7], .55),
  shield_hit: {
    source: "impacts/shield-block", palette: frost, seed: 9, light: .18,
    offset: [0, -31], crop: [-8, -45, 86, 44], scale: .90, life: .26, front: true,
    sourceFrames: [0, 2, 4, 6, 8, 11, 15, 20, 26, 34, 44, 56],
  },
  rail_flash: {
    source: "scrap/rail-discharge", palette: cyan, seed: 10, light: .15,
    offset: [0, 0], crop: [-8, -12, 88, 12], scale: 1, life: .14, front: true,
    sourceFrames: [0, 1, 2, 3, 5, 7, 10, 13],
  },
  rail_impact: strike(cyan, .48),
  plasma_impact: strike(prism, .65),
  scatter_flash: muzzle("scatter", heat, .12),
  plasma_flash: muzzle("plasma", prism, .16),
  cryo_flash: muzzle("cryo", frost, .19),
  missile_launch: muzzle("missile", heat, .16),
  scatter_round: munition("scatter", heat),
  plasma_round: munition("plasma", prism),
  cryo_round: munition("cryo", frost),
  rail_round: munition("rail", cyan),
  missile_round: munition("missile", heat),
  flak_round: munition("shell", heat),
  shock_round: munition("shock", prism),
  hostile_tracer: munition("rail", heat),
  hostile_shell: munition("shell", heat),
  hostile_missile: munition("missile", heat),
  hostile_frost: munition("cryo", frost),
  hostile_wave: munition("shock", ruby),
  hostile_muzzle: muzzle("plasma", heat, .11),
  hostile_cryo_flash: muzzle("cryo", frost, .17),
  shock_slash: {
    source: "melee/sword-slash", palette: prism, seed: 2, light: .15,
    offset: [0, -29], crop: [-6, -40, 83, 35], scale: .89, life: .23, front: true,
    sourceFrames: [3, 5, 7, 8, 10, 12, 14, 17, 21, 26, 33, 42], extra: { radius: 40, sparks: prism.slice(3, 7).reverse() },
  },
  cryo_impact: sectorClip("thermal-contact", frost, [-33, -29, 33, 29], .29, { style: "coolant" }),
  laser_sweep_hit: sectorClip("thermal-contact", heat, [-33, -29, 33, 29], .23, { style: "laser" }),
  aegis_ready: sectorClip("deflector", frost, [-8, -36, 30, 36], .8, { loop: true }),
  orbital_column: sectorClip("overhead-beam", prism, floorVolume, .48, { loop: true }),
  orbital_strike: sectorClip("overhead-beam", prism, floorVolume, .18),
  flux_field: sectorClip("gravity-markers", prism, floorVolume, 1.5, { loop: true, front: false }),
  barrier_field: sectorClip("lock-grid", neutral, [-4, -9, 101, 9], .8, { loop: true }),
  hazard_marker: sectorClip("target-box", neutral, [-3, -4, 68, 45], 1.0, { loop: true }),
  hazard_base: sectorClip("vent-grille", neutral, [-35, -7, 35, 6], .8, { loop: true }),
  aim_track: sectorClip("target-line", neutral, [-4, -4, 101, 4], 1.0, { loop: true }),
  attack_signal: sectorClip("attack-signal", neutral, [-14, -11, 14, 10], .8, { loop: true }),
  alloy_cleave: sectorClip("alloy-cleave", ruby, [-8, -30, 128, 20], .23),
};

await mkdir(assets, { recursive: true });
await mkdir(preview, { recursive: true });

const backdrop = [17, 31, 43];

function cutFrame(raw, source, area, w, h, opacity) {
  const clear = new Uint8ClampedArray(w * h * 4);
  const color = new Uint8ClampedArray(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const sx = area.x + Math.floor((x + .5) * area.w / w);
      const sy = area.y + Math.floor((y + .5) * area.h / h);
      const src = (sy * source.w + sx) * 4;
      const dst = (y * w + x) * 4;
      const border = Math.min(x, w - 1 - x, y, h - 1 - y);
      const fade = Math.min(1, border / 3);
      const valid = sx >= 0 && sy >= 0 && sx < source.w && sy < source.h;
      const alpha = valid ? Math.round(raw.clear[src + 3] * fade * opacity) : 0;
      for (let channel = 0; channel < 3; channel++) {
        const sourceColor = alpha > 7 ? raw.clear[src + channel] : 0;
        clear[dst + channel] = sourceColor;
        const bg = backdrop[channel];
        color[dst + channel] = Math.round(bg + (sourceColor - bg) * alpha / 255);
      }
      clear[dst + 3] = alpha > 7 ? alpha : 0;
      color[dst + 3] = 255;
    }
  }
  return { clear, color };
}

const manifest = { upstream: "https://github.com/patch-gg/pixelfx", revision, fx: {} };
for (const [name, spec] of Object.entries(effects)) {
  const fx = industrial[spec.source] ?? await loadEffect(spec.source);
  const [baseX, baseY] = fx.meta.origin;
  const [left, top, right, bottom] = spec.crop;
  const area = { x: baseX + spec.offset[0] + left, y: baseY + spec.offset[1] + top, w: right - left, h: bottom - top };
  const w = Math.round(area.w * spec.scale), h = Math.round(area.h * spec.scale);
  const pivot = [Math.round(-left * w / area.w), Math.round(-top * h / area.h)];
  const source = renderFrames(fx, {
    fps: 60, seed: spec.seed, bg: "none", actor: false,
    options: { palette: spec.palette, light: spec.light, ...spec.extra },
  });
  const frames = spec.sourceFrames.map((index, i) => ({
    ...cutFrame(source.frames[index], source, area, w, h, spec.loop ? 1 : Math.min(1, (spec.sourceFrames.length - 1 - i) / 3)),
    t: spec.life * i / spec.sourceFrames.length,
  }));
  if (!frames.some(({ clear }) => clear.some((value, index) => index % 4 === 3 && value > 0))) {
    throw new Error(`${name}: no visible pixels in the baked frames`);
  }
  const baked = { w, h, fps: frames.length / spec.life, n: frames.length, frames, pivot, margin: 0 };
  const result = spriteSheet({ ...fx, meta: { ...fx.meta, duration: spec.life } }, baked, name);
  const { columns } = result.json.meta.pixelfx;
  if (!columns) throw new Error(`${name}: PixelFx did not return atlas columns`);
  manifest.fx[name] = { source: spec.source, cell: [w, h], pivot, columns, frames: frames.length, life: spec.life, front: spec.front };
  await writeFile(join(assets, `${name}.png`), result.png);
  await writeFile(join(preview, `${name}.png`), contactSheet({ ...fx, meta: { ...fx.meta, size: [w, h], duration: spec.life } }, baked, { max: 8, zoom: 2 }));
  console.log(`${name}: ${frames.length} frames, ${w}×${h}, pivot ${pivot}`);
}

await writeFile(join(assets, "sheets.json"), JSON.stringify(manifest, null, 2) + "\n");

const script = [
  "# Generated by tools/asset_generators/bake_pixelfx.mjs.",
  "extends RefCounted",
  "",
  "const CLIPS := {",
];
for (const [name, item] of Object.entries(manifest.fx)) {
  script.push(
    `\t"${name}": {`,
    `\t\t"texture": preload("res://assets/effects/pixelfx/${name}.png"),`,
    `\t\t"cell": Vector2i(${item.cell.join(", ")}), "pivot": Vector2i(${item.pivot.join(", ")}),`,
    `\t\t"columns": ${item.columns}, "frames": ${item.frames}, "life": ${item.life}, "front": ${item.front},`,
    "\t},",
  );
}
script.push("}", "");
await writeFile(join(project, "scripts/combat/pixelfx_clips.gd"), script.join("\n"));
