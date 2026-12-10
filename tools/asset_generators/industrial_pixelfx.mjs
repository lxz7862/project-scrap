// PROJECT SCRAP effects authored for the PixelFx painter. Coordinates are native pixels.
function effect(name, size, origin, duration, loop, draw) {
  const meta = { name, size, origin, duration, loop, fps: 60, options: {}, bg: "dark" };
  return { id: name, meta, mod: { meta, draw } };
}

function pad(p, t, { palette: c, hex }) {
  p.poly([[-21, -1], [-17, -6], [17, -6], [21, -1], [21, 2], [-21, 2]], hex("#18252d"));
  p.rect(-20, 0, 40, 2, hex("#3c505a"));
  p.rect(-15, -6, 30, 2, hex("#76888b"));
  p.rect(-14, -4, 28, 3, hex("#2b3c45"));
  p.line(-17, -4, -19, -2, hex("#d49053"));
  p.line(17, -4, 19, -2, hex("#d49053"));
  p.rect(-12, -4, 5, 2, c[3]);
  p.rect(7, -4, 5, 2, c[3]);
  const lamp = Math.floor(t * 5) % 6 < 4 ? c[6] : c[3];
  p.line(-4, -2, 0, -5, lamp);
  p.line(0, -5, 4, -2, lamp);
  p.dot(-12, -4, lamp);
  p.dot(11, -4, lamp);
}

function hydraulic(p, t, { palette: c, hex }) {
  if (t >= .36) return;
  const age = t / .36;
  const heat = Math.pow(1 - age, 2);
  for (const x of [-15, 15]) {
    const length = Math.round(10 + 31 * Math.min(1, age * 4));
    p.poly([[x - 3, -3], [x - 2, -length + 5], [x, -length], [x + 2, -length + 8], [x + 3, -3]], c[3], heat * .55);
    p.line(x, -4, x, -length + 3, c[6], heat);
    p.line(x + 1, -3, x + 1, -10, c[8], heat);
  }
  for (let i = 0; i < 10; i++) {
    const side = i % 2 ? 1 : -1;
    const x = side * (5 + i * 1.0 + age * (12 + i));
    const y = -5 - age * (27 + (i % 3) * 11);
    p.line(x, y, x - side * 3, y + 2, i % 3 ? hex("#8ea5a8") : hex("#e2a66b"), heat * .67);
  }
}

function airflow(p, t, { palette: c }) {
  // Parallel lanes keep the lift force legible without filling the gap with color.
  for (let i = 0; i < 18; i++) {
    const u = (t / 1.5 + (i * .382) % 1) % 1;
    const x = -36 + (i % 7) * 12;
    const y = -7 - u * 163;
    const opacity = .43 * Math.sin(Math.PI * u);
    p.line(x, y, x, y + 6 + i % 5, c[3 + i % 3], opacity);
    if (i % 6 === 0) {
      p.line(x - 2, y + 3, x, y, c[5], opacity);
      p.line(x, y, x + 2, y + 3, c[5], opacity);
    }
  }
}

function rail(p, t, { palette: c }) {
  if (t >= .24) return;
  const fade = 1 - t / .24;
  const length = 82;
  p.rect(1, -2, length, 5, c[2], fade * .55);
  p.line(1, 0, length, 0, c[8], fade);
  p.line(1, 1, length - 3, 1, c[5], fade * .86);
  p.line(2, -1, 28, -1, c[6], fade * .8);
  const travel = t * 68;
  for (const side of [-1, 1]) {
    p.line(3 + travel, side * (3 + travel * .36), 13 + travel, side * (3 + travel * .47), c[4], fade * .66);
    p.rect(3, side * 4 - 1, 6, 2, c[5], fade * .82);
  }
  p.glow(9, 0, 7, c[4], fade * .28);
}

function muzzle(p, t, { palette: c, hex, style }) {
  if (t >= .25) return;
  const a = t / .25;
  const hot = Math.pow(1 - a, 3);
  const vent = Math.sin(a * Math.PI) * (1 - a);
  if (style === "scatter") {
    for (const slope of [-.34, -.11, .11, .34]) {
      const tip = 11 + a * 30;
      p.line(1, 0, tip, slope * tip, c[5], hot);
      p.line(2, 0, tip * .60, slope * tip * .60, c[8], hot);
    }
  } else if (style === "cryo") {
    for (let i = 0; i < 9; i++) {
      const x = 3 + a * (18 + i * 2);
      const y = (i - 4) * (1 + a * .75);
      p.line(x - 3, y, x + 2, y, c[2 + i % 4], Math.max(hot * .55, vent));
    }
    p.rect(0, -1, 12, 3, c[7], hot);
  } else if (style === "missile") {
    // A small kick from the nozzle. The projectile carries its own trailing exhaust.
    p.poly([[-7, 0], [-2, -3], [9, -2], [14, 0], [8, 2], [-2, 3]], c[4], hot);
    p.line(-4, 0, 9, 0, c[8], hot);
    p.rect(-9 - a * 7, -2, 11, 5, hex("#63727a"), vent * .8);
    p.line(-7 - a * 10, -2 - a * 4, 1, 0, hex("#829093"), vent);
  } else {
    p.poly([[0, 0], [7, -4], [18 + a * 9, 0], [7, 4]], c[4], hot);
    p.line(0, 0, 16 + a * 8, 0, c[8], hot);
    p.line(2, -3, 10, -2, c[6], hot * .72);
    p.line(2, 3, 10, 2, c[6], hot * .72);
  }
}

function round(p, t, { palette: c, hex, style }) {
  const beat = Math.floor(t * 48) % 4;
  switch (style) {
    case "missile":
      p.poly([[-7, -3], [2, -3], [7, 0], [2, 3], [-7, 3]], hex("#263943"));
      p.rect(-5, -2, 7, 4, hex("#809094"));
      p.line(-5, -2, 2, -2, hex("#c2cdca"));
      p.rect(-3, -2, 2, 4, c[4]);
      p.line(-8 - beat, 0, -5, 0, c[7]);
      p.line(-13 - beat, 0, -9 - beat, 0, c[4], .60);
      break;
    case "cryo":
      p.poly([[-10, 0], [-3, -3], [3, -2], [8, 0], [3, 2], [-4, 3]], c[2]);
      p.line(-5, 1, 6, -1, c[7]);
      p.line(-4, -2, 4, -1, c[5]);
      p.dot(-12 - beat, 2, c[4], .7);
      break;
    case "rail":
    case "scatter":
      p.line(style === "rail" ? -17 - beat : -8 - beat, 0, -1, 0, c[4], .58);
      p.line(-4, 0, 6, 0, c[8]);
      if (style === "rail") p.line(-8, 1, 3, 1, c[5]);
      break;
    case "shock":
      p.poly([[-6,-8], [1,-7], [7,0], [1,7], [-6,8], [1,0]], c[4]);
      p.line(1,-5, 5,0, c[8]);
      p.line(5,0, 1,5, c[8]);
      break;
    case "shell":
      p.poly([[-5, -2], [4, -2], [8, 0], [4, 2], [-5, 2]], hex("#33434c"));
      p.rect(-3, -1, 8, 3, c[4]);
      p.line(-2, -1, 4, -1, c[7]);
      p.line(-11 - beat, 0, -5, 0, hex("#849298"), .57);
      break;
    default:
      p.poly([[-12 - beat, 0], [-5, -2], [3, -3], [8, 0], [3, 3], [-5, 2]], c[3]);
      p.line(-4, 0, 6, 0, c[7]);
      p.line(-1, -1, 4, -1, c[8]);
  }
}

export function industrialEffects(hex) {
  function author(name, size, origin, duration, loop, draw) {
    return effect(name, size, origin, duration, loop, (p, t, options) =>
      draw(p, t, { ...options, palette: options.palette.map(hex), hex }));
  }

  return {
    "scrap/pad-ready": author("Pad ready lamps", [58, 22], [29, 13], 1.2, true, pad),
    "scrap/hydraulic-launch": author("Hydraulic thrust", [70, 64], [35, 55], .36, false, hydraulic),
    "scrap/vent-flow": author("Viaduct shaft airflow", [96, 200], [48, 191], 1.5, true, airflow),
    "scrap/rail-discharge": author("Rail discharge", [104, 37], [12, 18], .24, false, rail),
    "scrap/muzzle": author("Muzzle discharge", [72, 40], [22, 20], .25, false, muzzle),
    "scrap/round": author("Munition", [55, 32], [29, 16], .25, true, round),
  };
}
