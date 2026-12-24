export type V = [number, number, number];
export const palette = [
  "#21bda9",
  "#ff875b",
  "#382c52",
  "#fff6da",
  "#ffc93f",
  "#ac83f6",
  "#ef5186",
  "#538be9",
  "#9bc950",
];
export type Part = {
  k: number;
  c: number;
  a: number;
  b: number;
  s: V;
  r: number;
  mirror: boolean;
  hole?: boolean;
  brush?: V[];
};
export type Toy = {
  parts: Part[];
  name: string;
  height: number;
  slots: number[];
};
export const piece = (
  k: number,
  c: number,
  a = 0,
  b = 0,
  mirror = false,
): Part => ({ k, c, a, b, s: [1, 1, 1], r: 0, mirror });
export function start(): Toy {
  return {
    parts: [piece(0, 0), piece(6, 1, 0, 1.57), piece(12, 2, 0.38, 0.12, true)],
    name: "",
    height: 60,
    slots: palette.map((_, i) => i + 1),
  };
}
export const group = (p: Part) => Math.floor(p.k / 6);
const sizes: V[] = [
  [15, 13, 17],
  [14, 12, 13],
  [2.65, 2.4, 3.3],
  [5, 2, 1.8],
  [4, 3, 7],
  [3, 3, 6],
  [4, 5, 9],
  [5, 6, 6],
  [4, 8, 4],
  [8, 3, 9],
  [11, 10, 5],
  [12, 11, 4],
  [13, 4, 13],
  [4, 6, 6],
  [6, 6, 6],
];
export type Shape = {
  p: Part;
  id: number;
  o: V;
  d: V;
  angle: number;
  rank: number;
  host?: number;
};
export function layout(t: Toy, factor = 1) {
  const result: Shape[] = [];
  t.parts.forEach((p, id) => {
    const g = group(p),
      v = p.k % 6,
      min = g === 6 || g === 7 ? 3.12 : 1.34;
    const d = sizes[g].map((x, i) =>
      Math.max(
        min,
        x *
          p.s[i] *
          factor *
          [
            [1, 1, 1],
            [1.14, 1, 0.81],
            [0.84, 0.93, 1.24],
            [1.13, 1.06, 1],
            [1, 0.85, 1.12],
            [1.16, 0.94, 0.94],
          ][v][i],
      ),
    ) as V;
    const host =
      ([2, 3, 4, 5, 10, 11].includes(g) &&
        result.find((x) => group(x.p) === 1)) ||
      result[0];
    for (const sign of p.mirror ? [1, -1] : [1]) {
      const a = p.a * sign,
        b = p.b;
      let o: V = [0, 0, d[2] + 2];
      if (host) {
        const n = [
          Math.sin(a) * Math.cos(b),
          -Math.cos(a) * Math.cos(b),
          Math.sin(b),
        ];
        const depth = Math.min(...d);
        const surface = point(host, n as V);
        o = surface.map(
          (x, i) => x + n[i] * Math.max(0, depth - 1.6) * 0.66,
        ) as V;
        if (g === 7) o[2] = Math.max(o[2], d[2] + 0.35);
      }
      result.push({
        p,
        id,
        d,
        o,
        host: host?.id,
        angle: p.r * sign + (g === 6 ? -a * 0.25 : 0),
        rank: [2, 3].includes(g) ? 2 : g < 2 ? 0 : 1,
      });
    }
  });
  return result;
}
export function point(sh: Shape, v: V): V {
  const { p, d, o, angle } = sh;
  let [x, y, z] = v;
  const g = group(p),
    j = p.k % 6;
  if (j === 3 || g === 13) {
    const q = (x: number) => Math.sign(x) * Math.abs(x) ** 0.6;
    x = q(x);
    y = q(y);
    z = q(z);
  }
  const taper = g === 5 ? 0.49 : j === 4 ? 0.27 : j === 5 ? -0.23 : 0;
  x *= 1 - taper * z;
  y *= 1 - taper * z;
  if (g === 3) z += x * x * (j === 1 ? -1 : 1);
  if (g === 11) z += 0.42 * Math.cos(5 * Math.atan2(x, y)) * (x * x + y * y);
  let offset = 0;
  for (const [u, w, h] of p.brush || [])
    offset += h * Math.exp(-4 * ((x - u) ** 2 + (z - w) ** 2));
  y *= Math.max(0.82, Math.min(1.65, 1 + offset));
  const c = Math.cos(angle),
    s = Math.sin(angle);
  return [
    o[0] + x * d[0] * c + z * d[2] * s,
    o[1] + y * d[1],
    o[2] - x * d[0] * s + z * d[2] * c,
  ];
}
export function addPart(k: number, sym = true) {
  const g = Math.floor(k / 6);
  return piece(
    k,
    [0, 1, 2, 6, 1, 4, 0, 1, 0, 5, 7, 4, 6, 2, 5][g],
    [0, 0, 0.38, 0, 1, 0.6, 1.52, 0.68, 3.14, 2.25, 0, 0, 3.14, 1.56, 0][g],
    [
      0, 1.57, 0.14, -0.38, 0.8, 1.02, 0, -1.02, -0.35, 0.2, 1.36, 1.47, 0.05,
      -0.65, 0,
    ][g],
    sym && [2, 4, 5, 6, 7, 9, 13].includes(g),
  );
}
export function preset(i: number) {
  const t = start();
  t.parts = [
    [0, 6, 12, 18, 24, 36, 42, 48],
    [4, 7, 13, 19, 30, 37, 43],
    [3, 9, 15, 18, 39, 45],
    [1, 8, 12, 18, 31, 36, 42, 50],
    [5, 6, 12, 18, 66, 72, 36, 42],
    [3, 9, 12, 78],
    [],
  ][i].map((k) => addPart(k));
  if (i === 5) {
    t.parts[0].s = [1, 1.5, 0.65];
    t.parts[3].a = 1;
    t.parts.push({ ...addPart(78), a: 2.14 });
  }
  if (i === 3) t.parts[0].c = t.parts[1].c = 8;
  if (i === 4) t.parts[0].c = 5;
  return t;
}
