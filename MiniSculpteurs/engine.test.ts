import init from "manifold-3d";
import { expect, test } from "vitest";
import { strFromU8, unzipSync } from "fflate";
import { make } from "./engine";
import { start, piece, preset, layout, type Toy } from "./model";
const lib = await init();
lib.setup();
function verify(t: Toy) {
  const r = make(lib, t);
  expect(r.dims[2]).toBeCloseTo(t.height, 1);
  expect(r.minJoint).toBeGreaterThanOrEqual(1);
  expect(r.volume).toBeGreaterThan(0);
  const files = unzipSync(r.mf),
    xml = strFromU8(files["3D/3dmodel.model"]);
  expect(xml).toContain("<components>");
  const data = new DataView(r.stl.buffer);
  expect(data.getUint32(80, true) * 50 + 84).toBe(r.stl.length);
  function solid(vertices: number[], indices: number[]) {
    const mesh = new lib.Mesh({
      numProp: 3,
      vertProperties: new Float32Array(vertices),
      triVerts: new Uint32Array(indices),
    });
    const m = new lib.Manifold(mesh);
    expect(m.status()).toBe("NoError");
    expect(m.volume()).toBeGreaterThan(0);
    return m;
  }
  const vs: number[] = [],
    fs: number[] = [],
    map = new Map<string, number>();
  for (let i = 84; i < data.byteLength; i += 50)
    for (let j = 12; j < 48; j += 12) {
      const xyz = [0, 4, 8].map((k) => data.getFloat32(i + j + k, true)),
        key = xyz.join();
      if (!map.has(key)) {
        map.set(key, map.size);
        vs.push(...xyz);
      }
      fs.push(map.get(key)!);
    }
  const stl = solid(vs, fs);
  expect(stl.boundingBox().min[2]).toBe(0);
  expect(stl.volume()).toBeCloseTo(r.volume, 1);
  stl.delete();
  const parts = xml
    .split("<mesh>")
    .slice(1)
    .map((s) => {
      const nums = (tag: string) =>
        [
          ...s
            .split("</mesh>")[0]
            .matchAll(new RegExp("<" + tag + " [^>]+", "g")),
        ].flatMap((m) =>
          [...m[0].matchAll(/"([^"]+)"/g)].map((v) => Number(v[1])),
        );
      return solid(nums("vertex"), nums("triangle"));
    });
  expect(parts.length).toBe(r.colors.length);
  expect(parts.reduce((v, p) => v + p.volume(), 0)).toBeCloseTo(r.volume, 1);
  parts.forEach((p, i) => {
    for (const q of parts.slice(i + 1)) {
      const intersection = p.intersect(q);
      expect(intersection.volume()).toBeLessThan(0.01);
      intersection.delete();
    }
    p.delete();
  });
}
test("corps tête yeux", () => {
  verify(start());
  expect(make(lib, start()).colors.length).toBe(3);
});
test("diamètres contraints", () => {
  const t = start();
  t.parts.push(piece(36, 1));
  expect(Math.min(...layout(t, 0.1)[4].d) * 2).toBeGreaterThanOrEqual(5);
  expect(Math.min(...layout(t, 0.1)[2].d) * 2).toBeGreaterThanOrEqual(2);
});
test("socle signé et perçage", () => {
  const t = start();
  t.name = "LEO";
  t.parts[0].hole = true;
  verify(t);
  expect(make(lib, t).colors).toContain(3);
});
test("cent figurines", () => {
  let seed = 341;
  const rand = () =>
    (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
  const errors: string[] = [];
  for (let i = 0; i < 100; i++) {
    const t = start();
    t.height = i === 0 ? 40 : i === 1 ? 150 : Math.round(40 + 110 * rand());
    t.parts[0].k = Math.floor(rand() * 6);
    t.parts[1].k = 6 + Math.floor(rand() * 6);
    t.parts[2].a = 0.29 + rand() * 0.28;
    for (let j = 0; j < 1 + (i % 4); j++)
      t.parts.push(
        piece(
          18 + Math.floor(rand() * 72),
          Math.floor(rand() * 9),
          rand() * 3,
          0.9 - rand() * 1.8,
          j === 0,
        ),
      );
    try {
      verify(t);
    } catch (e) {
      errors.push(i + " " + String(e));
    }
  }
  expect(errors).toEqual([]);
}, 240000);
test("départs aux hauteurs limites", () => {
  for (let i = 0; i < 6; i++)
    for (const height of [40, 60, 150]) {
      const t = preset(i);
      t.height = height;
      try {
        verify(t);
      } catch (err) {
        throw Error(i + " à " + height + " mm : " + err);
      }
    }
}, 60000);
