import { beforeAll, expect, test } from "vitest";
import init from "replicad-opencascadejs";
import manifold from "manifold-3d";
import { packageCAD, make } from "./engine";
import { preset } from "./model";
test("socle et perçage sur figurine", async () => {
  const lib = await manifold();
  lib.setup();
  const t = preset(0);
  const base = make(lib, t);
  for (const cut of [false, true]) {
    const d = cut
      ? { ...example(4), ops: [feature("cylinder", { r: 2, x: 17, h: 6 })] }
      : example(5);
    const b = await buildModel(d);
    const pack = make(lib, t, 36, {
      meshes: b.solids.map((s) =>
        s.mesh({ tolerance: 0.025, angularTolerance: 0.13 }),
      ),
      tints: [5],
      cut,
    });
    expect(pack.preview?.length).toBe(pack.colors.length);
    expect(pack.volume > base.volume).toBe(!cut);
  }
}, 30000);
test("3MF des solides de CAO", async () => {
  const lib = await manifold();
  lib.setup();
  for (const d of [
    example(0),
    example(1),
    {
      ...example(4),
      ops: [feature("block"), feature("cylinder", { x: 65 }, 3)],
    },
  ]) {
    const b = await buildModel(d);
    const out = packageCAD(
      lib,
      b.solids.map((s) => s.mesh({ tolerance: 0.025, angularTolerance: 0.13 })),
      [0, 2],
    );
    expect(out.volume / measureVolume(b)).toBeCloseTo(1, 2);
    expect(out.colors.length).toBe(b.solids.length);
  }
}, 30000);
import { setOC, measureVolume } from "replicad";
import { buildModel, inspect, output, interference } from "./cad-kernel";
import {
  feature,
  example,
  creates,
  family,
  numberOf,
  parameters,
  type Kind,
} from "./cad-model";
beforeAll(async () => setOC(await init()), 30000);
test("expressions", () => {
  expect(
    numberOf("-(vis+jeu)*2/3", parameters("vis = 6\njeu=0,3")),
  ).toBeCloseTo(-4.2);
  expect(() => numberOf("console.log(5)", new Map())).toThrow();
});
for (const k of Object.keys(family) as Kind[])
  if (k !== "step")
    test(
      k,
      async () => {
        const ops = creates(k) ? [] : [feature("block", { round: 0 })];
        if (k === "mate" || k === "combine")
          ops.push(feature("block", { x: 40 }, 3));
        if (k === "polar") ops[0].fields.x = "55";
        ops.push(feature(k, {}, 0));
        const result = inspect(await buildModel({ ...example(4), ops }));
        expect(result.volume).toBeGreaterThan(0);
        expect(result.indices.length).toBeGreaterThan(0);
      },
      30000,
    );
for (let i = 0; i < 4; i++)
  test(
    example(i).name,
    async () => {
      const b = await buildModel(example(i));
      expect(inspect(b).count).toBe(1);
    },
    30000,
  );
test("modification des cotes et aller-retour STEP", async () => {
  const d = example();
  const b = await buildModel(d),
    v = measureVolume(b);
  d.params = d.params.replace("32", "36");
  expect(measureVolume(await buildModel(d))).toBeGreaterThan(v);
  const bytes = await output(b, "step");
  const op = feature("step");
  op.source = Buffer.from(bytes).toString("base64");
  const copy = await buildModel({ ...d, ops: [op] });
  expect(measureVolume(copy)).toBeCloseTo(v, 2);
  const stl = await output(copy, "stl");
  expect(stl.length).toBe(
    84 + 50 * new DataView(stl.buffer).getUint32(80, true),
  );
  expect(new TextDecoder().decode(await output(copy, "svg"))).toContain("<svg");
}, 30000);
test("assemblage et détection de collision", async () => {
  const ops = [
    feature("block", { round: 0 }),
    feature("block", { round: 0, x: 40 }, 3),
  ];
  const doc = { ...example(4), ops };
  expect(interference(await buildModel(doc))).toContain("6400.000");
  ops.push(feature("mate", { gap: 2 }));
  expect(interference(await buildModel(doc))).toContain("2.000");
});
