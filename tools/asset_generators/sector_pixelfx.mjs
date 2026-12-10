// PROJECT SCRAP sector effects. Hazards share a 64×96 nominal footprint at the deck.
function vent(p, t, { palette: c, style }) {
  const cold = style === "coolant" || style === "floor-burst";
  const phase = t / 1.05;
  const strength = style === "floor-burst" ? Math.max(0, 1 - phase) : 1;
  for (let i = 0; i < 17; i++) {
    const f = (phase * (i % 2 ? 2 : 3) + i * .381) % 1;
    const lane = (i % 5 - 2) * 8;
    const rise = f * (86 + i % 7);
    const drift = (i % 3 - 1) * f * (cold ? 13 : 5);
    const x = lane + drift;
    const y = -4 - rise;
    const fade = Math.sin(f * Math.PI) * strength;
    if (cold) {
      p.disc(x, y, 2 + f * 5, c[2 + i % 3], fade * .21);
      p.line(x, y, x - drift * .25, y + 5 + i % 5, c[5 + i % 3], fade * .75);
      p.dot(x + 2, y - 2, c[8], fade * .55);
    } else {
      p.line(x, y, x - drift * .35, y + 6 + i % 5, c[3 + i % 4], fade * .72);
      p.dot(x, y - 2, c[7], fade * .8);
    }
  }
  for (let i = 0; i < 3; i++) {
    const x = (i - 1) * 16;
    const top = -Math.round((cold ? 19 : 46) + 6 * Math.sin(phase * Math.PI * 8 + i * 2));
    if (cold) {
      p.rect(x - 6, -3, 12, 2, c[5], strength * .60);
      p.disc(x, top * .45, 7, c[3], strength * .43);
      p.line(x, -3, x + 1, top, c[7], strength * .80);
      p.line(x - 3, -3, x - 2, top + 4, c[5], strength * .65);
    } else {
      p.poly([[x - 7, -1], [x - 3, top + 8], [x + 1, top], [x + 5, top + 10], [x + 7, -1]], c[4], .72);
      p.line(x, -2, x + 1, top + 5, c[7], .72);
      p.line(x + 1, -2, x + 1, -15, c[8], .88);
    }
  }
}

function conductors(p, t, { palette: c, style }) {
  const tick = Math.floor(t * 24) % 18;
  const ground = style === "rail";
  const fork = (i, x, y) => {
    const dx = ((tick * 7 + i * 13) % 19) - 9;
    const glow = .5 + (tick + i) % 4 * .15;
    const peak = Math.min(-8, y - 14 - (i * 13 + tick * 7) % (ground ? 41 : 75));
    p.line(x + 1, y, x + dx + 1, peak + 12, c[4], .65);
    p.line(x, y, x + dx, peak + 12, c[6], glow);
    p.line(x + dx, peak + 12, x - dx * .40, peak + 4, c[7]);
    p.line(x - dx * .40, peak + 4, x + dx * .64, peak, c[5], glow);
    p.dot(x + dx * .64 + 2, peak - 2, c[8], glow);
    p.line(x, -1, x + dx * .32, y - 4, c[7], glow * .75);
  };
  for (let i = 0; i < 5; i++) {
    const x = -26 + i * 13;
    p.rect(x - 3, -3, 7, 3, c[3]);
    p.line(x - 2, -3, x + 2, -3, c[7], .85);
    if (ground || (tick + i) % 3 !== 0) fork(i, x, -4 - (i % 2) * 9);
  }
  if (ground) p.line(-28, -2, 28, -2, c[5], .7);
}

function overheadBeam(p, t, { palette: c }) {
  const ripple = Math.round(3 + 4 * Math.sin(t * Math.PI * 8));
  p.rect(-30, -96, 60, 96, c[2], .19);
  for (const x of [-26, 25]) p.line(x, -96, x, -1, c[4], .69);
  p.rect(-14, -96, 28, 96, c[6], .58);
  p.rect(-5, -96, 10, 96, c[7]);
  p.rect(-3, -96, 6, 96, c[8]);
  p.rect(-29, -96, 58, 3, c[7], .86);
  p.rect(-31, -3, 62, 3, c[6], .70);
  for (const side of [-1, 1]) {
    p.line(side * 7, -2, side * (19 + ripple), -6, c[8], .78);
    p.dot(side * (25 + ripple), -9, c[6], .67);
  }
}

function gravity(p, t, { palette: c }) {
  const phase = t / 1.5;
  for (const x of [-30, 29]) {
    for (let y = -94; y < 0; y += 12) p.line(x, y, x, y + 4, c[4], .52);
    p.line(x, -94, x - Math.sign(x) * 6, -94, c[6], .83);
    p.line(x, -2, x - Math.sign(x) * 6, -2, c[6], .83);
  }
  for (let i = 0; i < 9; i++) {
    const f = (phase + i * .292) % 1;
    const x = (i % 3 - 1) * 14;
    const y = -5 - f * 85;
    const a = .72 * Math.sin(f * Math.PI);
    p.line(x - 3, y + 2, x, y, c[5], a);
    p.line(x, y, x + 3, y + 2, c[5], a);
  }
}

function barrier(p, t, { palette: c }) {
  const k = Math.floor(t * 20) % 16;
  p.rect(0, -4, 96, 8, c[3], .64);
  p.rect(0, -1, 96, 2, c[8]);
  p.line(0, -4, 95, -4, c[5], .62);
  p.line(0, 3, 95, 3, c[5], .62);
  for (let x = k; x < 96; x += 16) p.line(x, -3, Math.min(x + 2, 95), 2, c[8], .82);
  p.rect(0, -5, 4, 10, c[5]);
  p.rect(92, -5, 4, 10, c[5]);
}

function zone(p, t, { palette: c }) {
  const a = .76 + .16 * Math.sin(t * Math.PI * 4);
  for (const y of [0, 39]) {
    for (let x = 15; x <= 47; x += 8) p.line(x, y, x + 3, y, c[6], a);
  }
  for (const x of [0, 63]) {
    const sign = x ? -1 : 1;
    for (const y of [0, 39]) {
      p.line(x, y, x + sign * 12, y, c[7], a);
      p.line(x, y, x, y + (y ? -7 : 7), c[7], a);
    }
    p.line(x, 9, x, 30, c[5], .35);
  }
  for (let x = 17; x < 48; x += 7) p.line(x, 36, x + 3, 33, c[5], a * .68);
}

function base(p, t, { palette: c, hex }) {
  p.rect(-31, -2, 62, 4, hex("#172532"));
  p.line(-30, -3, 29, -3, c[3], .52);
  for (let x = -27; x <= 27; x += 8) {
    p.rect(x, -2, 4, 2, c[4], .54);
    p.dot(x + 2, -3, c[5], .78);
  }
}

function aim(p, t, { palette: c }) {
  for (let x = 0; x < 96; x += 8) p.line(x, 0, x + 4, 0, c[6], .87);
  p.line(0, -1, 0, 1, c[7]);
  p.line(95, -1, 95, 1, c[7]);
}

function tell(p, t, { palette: c }) {
  const progress = Math.min(1, t / .8);
  p.poly([[-11, -6], [11, -6], [7, 6], [-7, 6]], c[1], .88);
  p.line(-10, -6, -4, -6, c[7]);
  p.line(4, -6, 10, -6, c[7]);
  p.line(-10, -5, -8, -1, c[6]);
  p.line(10, -5, 8, -1, c[6]);
  p.rect(-1, -4, 2, 4, c[8]);
  p.rect(-1, 1, 2, 1, c[8]);
  p.rect(-7, 4, Math.max(1, Math.round(14 * progress)), 1, c[6]);
}

function transfer(p, t, { palette: c, style }) {
  const f = t / .56;
  const a = Math.pow(Math.max(0, 1 - f), 1.25);
  const radius = style === "spawn" ? 23 : 27;
  const altitude = style === "spawn" ? 57 : 76;
  const sweep = -altitude * f;
  for (const side of [-1, 1]) {
    const x = side * radius;
    p.line(x, -2, x - side * 12, -2, c[7], a);
    p.line(x, -2, x, -7, c[5], a);
    p.line(x, -altitude, x, -8, c[4], a * .43);
  }
  p.line(-radius, sweep, radius, sweep, c[7], a * .86);
  p.line(-radius + 3, sweep + 2, radius - 3, sweep + 2, c[4], a * .53);
  for (let i = 0; i < 20; i++) {
    const x = (i * 23) % (radius * 2) - radius;
    const y = -6 - ((i * 41) % altitude) + f * (i % 2 ? -18 : 12);
    if (y < -1) p.rect(x, y, 1 + (i % 3), 2, c[4 + i % 4], a * .63);
  }
}

function slam(p, t, { palette: c, hex }) {
  const f = t / .56;
  const a = Math.pow(Math.max(0, 1 - f), 1.20);
  const reach = 12 + 116 * (1 - Math.pow(1 - f, 3));
  for (const side of [-1, 1]) {
    const head = side * reach;
    p.line(head - side * Math.min(reach, 58), -1, head, -1, c[5], a * .85);
    p.line(head - side * Math.min(reach, 24), -3, head, -3, c[8], Math.min(1, a * 1.5));
    p.line(head, -3, head - side * 10, -10, c[7], a);
  }
  for (let i = 0; i < 24; i++) {
    const side = i % 2 ? -1 : 1;
    const x = side * (i + f * (35 + (i * 23 % 73)));
    const y = -2 - Math.sin(f * Math.PI) * (4 + (i * 11) % 22);
    const color = i % 4 ? hex("#778891") : c[7];
    p.line(x, y, x + side * (1 + i % 4), y + i % 2, color, a * .76);
    if (i % 3 === 0) p.disc(x, y + 2, 2 + f * 5, hex("#53626b"), a * .38);
  }
}

function cooling(p, t, { palette: c, hex }) {
  const f = t / .64;
  const a = Math.max(0, 1 - f);
  for (const side of [-1, 1]) {
    const x = side * 19;
    p.rect(x - 7, -6, 14, 3, c[5], a * .83);
    p.rect(x - 5, -5, 10, 1, c[8], a);
    for (let i = 1; i <= 7; i++) {
      const y = -7 - f * (16 + i * 4) - i;
      const dx = side * f * i + (i % 4) * 2 - 3;
      p.disc(x + dx, y, 2 + f * 6, hex("#849ba3"), a * .28);
      p.line(x + dx, y, x + dx + side * 4, y - 3, c[3 + i % 4], a * .54);
    }
  }
}

function cleave(p, t, { palette: c }) {
  const f = t / .26;
  const a = Math.max(0, 1 - f);
  const tip = 23 + 89 * Math.min(1, f * 3.7);
  p.poly([[0, -5], [tip, -23], [tip + 9, -17], [tip * .74, 3], [8, 6]], c[3], a * .66);
  p.line(0, -3, tip, -20, c[8], a);
  p.line(tip, -20, tip + 7, -16, c[7], a);
  p.line(7, 4, tip * .73, 1, c[6], a * .69);
  for (let i = 0; i < 7; i++) {
    const x = tip * (.20 + i * .1) + f * i;
    const y = -3 - i * 3 - f * (2 + i);
    p.line(x, y, x + 3 + i % 3, y - 1, c[5 + i % 3], a * .86);
  }
}

function contact(p, t, { palette: c, style }) {
  const cold = style === "coolant";
  const f = t / .30;
  const a = Math.pow(Math.max(0, 1 - f), 1.4);
  for (let i = 0; i < 12; i++) {
    const ray = i * Math.PI * 2 / 12;
    const reach = 2 + f * (10 + i % 5 * 5);
    const x = Math.cos(ray) * reach;
    const y = Math.sin(ray) * reach * .72;
    if (cold) p.disc(x, y - 6 * f, 2 + f * 4, c[3 + i % 3], a * .36);
    const length = cold ? 2 : 3 + i % 4;
    p.line(x, y, x + Math.cos(ray) * length, y + Math.sin(ray) * length, c[6 + i % 3], a);
  }
  p.rect(-3, -1, 7, 3, c[8], a * .90);
}

function deflector(p, t, { palette: c }) {
  const a = .68 + .18 * Math.sin(t * Math.PI * 4);
  p.poly([[4, -23], [12, -31], [22, -15], [22, 16], [13, 31], [5, 23]], c[2], .28);
  p.line(12, -31, 22, -15, c[7], a);
  p.line(22, -15, 22, 16, c[6], a * .85);
  p.line(22, 16, 13, 31, c[7], a);
  for (const side of [-1, 1]) {
    p.line(5, side * 22, 13, side * 29, c[6], a * .62);
    p.rect(19, side * 9 - 2, 6, 4, c[5], a);
  }
}

export function sectorEffects(hex) {
  function author(name, size, origin, duration, loop, draw) {
    const meta = { name, size, origin, duration, loop, fps: 60, bg: "dark", options: {} };
    const render = (p, t, options) => draw(p, t, { ...options, palette: options.palette.map(hex), hex });
    return { id: name, meta, mod: { meta, draw: render } };
  }
  return {
    "scrap/pressurized-vent": author("Pressurized vent", [78, 112], [39, 104], 1.05, true, vent),
    "scrap/conductors": author("Conductor discharge", [78, 112], [39, 104], .75, true, conductors),
    "scrap/overhead-beam": author("Overhead emitter", [78, 112], [39, 104], .5, true, overheadBeam),
    "scrap/gravity-markers": author("Gravity lane sensors", [78, 112], [39, 104], 1.5, true, gravity),
    "scrap/lock-grid": author("Lock-grid emitter", [112, 26], [8, 13], .8, true, barrier),
    "scrap/target-box": author("Target brackets", [76, 56], [5, 7], 1.0, true, zone),
    "scrap/vent-grille": author("Vent grille", [76, 20], [38, 11], .8, true, base),
    "scrap/target-line": author("Targeting strip", [112, 20], [8, 10], 1.0, true, aim),
    "scrap/attack-signal": author("Hostile alert", [34, 26], [17, 13], .8, false, tell),
    "scrap/transfer-scan": author("Transfer scan", [70, 112], [35, 93], .56, false, transfer),
    "scrap/deck-impact": author("Deck impact", [284, 64], [142, 51], .56, false, slam),
    "scrap/heat-exchangers": author("Heat exchanger blow-off", [94, 90], [47, 72], .64, false, cooling),
    "scrap/thermal-contact": author("Thermal contact", [96, 82], [48, 41], .30, false, contact),
    "scrap/deflector": author("Segmented deflector", [58, 80], [25, 40], .8, true, deflector),
    "scrap/alloy-cleave": author("Powered alloy cleave", [152, 62], [15, 36], .26, false, cleave),
  };
}
