import type { Manifold, ManifoldToplevel } from "manifold-3d";
import { zipSync, strToU8 } from "fflate";
import { layout, point, palette, type V, type Toy } from "./model";
function meshData(m: Manifold) {
  const mesh = m.getMesh(),
    a = mesh.vertProperties,
    f = mesh.triVerts;
  let vertices = "",
    triangles = "",
    support = 0;
  const stl = new Uint8Array(84 + (50 * f.length) / 3),
    view = new DataView(stl.buffer);
  view.setUint32(80, f.length / 3, true);
  for (let i = 0; i < a.length; i += 3)
    vertices +=
      '<vertex x="' + a[i] + '" y="' + a[i + 1] + '" z="' + a[i + 2] + '"/>';
  for (let i = 0; i < f.length; i += 3) {
    const [p, q, r] = [f[i], f[i + 1], f[i + 2]];
    triangles += '<triangle v1="' + p + '" v2="' + q + '" v3="' + r + '"/>';
    const [A, B, C] = [p, q, r].map((k) => a.subarray(3 * k, 3 * k + 3));
    const [x, y, z] = B.map((v, k) => v - A[k]),
      [u, v, w] = C.map((v, k) => v - A[k]);
    const n = [y * w - z * v, z * u - x * w, x * v - y * u],
      len = Math.hypot(...n);
    if (!len) throw Error("Triangle dégénéré");
    if (n[2] / len < -0.766 && Math.min(A[2], B[2], C[2]) > 0.2)
      support += len / 2;
    [...n.map((x) => x / len), ...A, ...B, ...C].forEach((value, k) =>
      view.setFloat32(84 + (50 * i) / 3 + 4 * k, value, true),
    );
  }
  return {
    xml:
      "<mesh><vertices>" +
      vertices +
      "</vertices><triangles>" +
      triangles +
      "</triangles></mesh>",
    stl,
    support,
  };
}
type Addon = {
  meshes: { vertices: number[]; triangles: number[] }[];
  tints: number[];
  cut: boolean;
};
export function make(lib: ManifoldToplevel, t: Toy, res = 36, addon?: Addon) {
  const M = lib.Manifold,
    trash: Manifold[] = [];
  function keep(m: Manifold) {
    trash.push(m);
    return m;
  }
  try {
    const sphere = keep(M.sphere(1, res));
    let scale = (t.height - 3) / 56;
    function shapes() {
      return layout(t, scale)
        .sort((a, b) => b.rank - a.rank || b.id - a.id)
        .map((sh) => {
          let m = keep(
            sphere.warp((v) => {
              const xyz = point(sh, v);
              xyz.forEach((x, i) => (v[i] = x));
            }),
          );
          if (sh.p.hole) {
            const hole = keep(
              keep(
                keep(
                  M.cylinder(500, Math.min(...sh.d) * 0.36, -1, 32, true),
                ).rotate([90, 0, 0]),
              ).translate(sh.o),
            );
            m = keep(m.subtract(hole));
          }
          return { m, c: sh.p.c, d: sh.d, sh };
        });
    }
    let list = shapes();
    for (let j = 0; j < 9; j++) {
      const top = Math.max(...list.map((x) => x.m.boundingBox().max[2]));
      if (Math.abs(top - t.height) < 0.001) break;
      scale *= (t.height - 2) / (top - 2);
      list = shapes();
    }
    // Mesure la longueur de matière commune par des rayons traversant l'intersection.
    let minJoint = Infinity;
    for (const { m, sh } of list) {
      if (sh.host === undefined) continue;
      const parent = list.find((x) => x.sh.id === sh.host)!;
      const common = keep(m.intersect(parent.m));
      if (common.isEmpty())
        throw Error("Une pièce ne touche plus son support.");
      const { min, max } = common.boundingBox();
      const axis = sh.o.map((v, i) => v - parent.sh.o[i]);
      const len = Math.hypot(...axis) || 1;
      const direction = axis.map((v) => v / len);
      let joint = 0;
      for (const u of [0.5, 0.3, 0.7, 0.15, 0.85]) {
        const center = min.map((v, i) => v + (max[i] - v) * u);
        const from = center.map((v, i) => v - 500 * direction[i]) as V;
        const to = center.map((v, i) => v + 500 * direction[i]) as V;
        const hits = common
          .rayCast(from, to)
          .map((h) => h.distance)
          .sort((a, b) => a - b);
        for (let j = 1; j < hits.length; j += 2)
          joint = Math.max(joint, (hits[j] - hits[j - 1]) * 1000);
        if (joint >= 1) break;
      }
      if (joint < 1)
        throw Error("Attache à renforcer sur la pièce " + (sh.id + 1));
      minJoint = Math.min(minJoint, joint);
    }
    const bounds = list.map((x) => x.m.boundingBox());
    const radius =
      Math.max(
        ...list[0].d.slice(0, 2),
        ...bounds.flatMap((b) =>
          [...b.min.slice(0, 2), ...b.max.slice(0, 2)].map(Math.abs),
        ),
      ) * 1.07;
    let base = keep(M.cylinder(4, radius, radius - 0.8, 64));
    const word = t.name.trim();
    if (word) {
      // Alphabet sur cinq rangées de trois colonnes, en relief sur une plaque solidaire.
      const letters =
        "25755 65656 34443 65556 74647 74644 34553 55755 72227 11152 55655 44447 57755 57775 75557 75744 75573 75655 34716 72222 55557 55552 55775 55255 55222 71247".split(
          " ",
        );
      const width = word.length * 5 + 2;
      const block = (
        w: number,
        h: number,
        z: number,
        x: number,
        y: number,
        b: number,
      ) => keep(keep(M.cube([w, h, z])).translate([x, y, b]));
      base = keep(
        base.add(
          block(
            width,
            Math.max(6, radius * 0.45),
            8,
            -width / 2,
            -radius - 1,
            0,
          ),
        ),
      );
      const strokes: Manifold[] = [];
      for (const [i, l] of [...word].entries()) {
        const rows = letters[l.charCodeAt(0) - 65];
        if (!rows) continue;
        for (let j = 0; j < 5; j++)
          for (let k = 0; k < 3; k++)
            if (Number(rows[j]) & (4 >> k))
              strokes.push(
                block(
                  1.3,
                  2.2,
                  1.3,
                  -width / 2 + 1.5 + i * 5 + k * 1.2,
                  -radius - 2.1,
                  5.75 - j * 1.2,
                ),
              );
      }
      const relief = keep(M.union(strokes));
      list.unshift({
        m: relief,
        c: t.parts[0].c === 3 ? 2 : 3,
        d: [width, 2, 6],
        sh: list[0].sh,
      });
    }
    const clip = keep(keep(M.cube([500, 500, 250])).translate([-250, -250, 0]));
    list.push({
      m: base,
      c: t.parts[0].c,
      d: [radius, radius, 2],
      sh: list[0].sh,
    });
    let all: Manifold | undefined;
    const colors = new Map<number, Manifold>();
    for (const { m, c } of list) {
      const solid = m.boundingBox().min[2] < 0 ? keep(m.intersect(clip)) : m;
      const part = all ? keep(solid.subtract(all)) : solid;
      if (part.volume() > 1e-7)
        colors.set(c, colors.has(c) ? keep(colors.get(c)!.add(part)) : part);
      all = all ? keep(all.add(solid)) : solid;
    }
    if (
      !all ||
      all.status() !== "NoError" ||
      all.volume() <= 0 ||
      all.decompose().map(keep).length !== 1
    )
      throw Error("Pièce isolée ou maillage ouvert");
    if (addon) {
      const initial = all.volume();
      for (const [i, raw] of addon.meshes.entries()) {
        const mesh = new lib.Mesh({
          numProp: 3,
          vertProperties: new Float32Array(raw.vertices),
          triVerts: new Uint32Array(raw.triangles),
        }).merge(0.0001);
        const tool = keep(new lib.Manifold(mesh));
        if (tool.status() !== "NoError" || tool.volume() <= 0)
          throw Error("Corps CAO ouvert");
        if (!addon.cut && tool.boundingBox().min[2] < -0.001)
          throw Error("Remontez le corps CAO au-dessus du plateau");
        if (!addon.cut && keep(all.intersect(tool)).volume() < 1)
          throw Error("Rapprochez le corps CAO pour former une attache");
        for (const [c, m] of colors) {
          const rest = keep(m.subtract(tool));
          if (rest.volume() < 1e-6) colors.delete(c);
          else colors.set(c, rest);
        }
        if (addon.cut) all = keep(all.subtract(tool));
        else {
          const c = addon.tints[i] ?? 0;
          colors.set(c, colors.has(c) ? keep(colors.get(c)!.add(tool)) : tool);
          all = keep(all.add(tool));
        }
      }
      if (
        all.status() !== "NoError" ||
        all.volume() <= 0 ||
        all.decompose().map(keep).length !== 1
      )
        throw Error("Cette opération détache une pièce");
      if (Math.abs(initial - all.volume()) < 0.001)
        throw Error("Cette opération ne modifie pas la forme du jouet");
      if (
        all.boundingBox().max[2] > 150.001 ||
        all.boundingBox().min[2] > 0.001
      )
        throw Error("Vérifiez la hauteur ou le contact avec le plateau");
    }
    const pack = packageSolids(all, colors, t.slots, minJoint, keep);
    const preview = addon
      ? [...colors].map(([color, m]) => {
          const g = m.getMesh();
          return {
            color,
            positions: g.vertProperties.slice(),
            indices: g.triVerts.slice(),
          };
        })
      : undefined;
    return { ...pack, preview };
  } finally {
    trash.reverse().forEach((m) => m.delete());
  }
}
function packageSolids(
  all: Manifold,
  colors: Map<number, Manifold>,
  slots: number[],
  minJoint: number,
  keep: (m: Manifold) => Manifold,
) {
  const box = all.boundingBox(),
    delta = box.min.map((x, i) => (i === 2 ? -x : -(x + box.max[i]) / 2)) as V;
  const solid = keep(all.translate(delta)),
    { stl, support } = meshData(solid);
  let objects = "",
    components = "",
    meta = "",
    materials = "",
    i = 0,
    sum = 0;
  for (const [c, m] of colors) {
    if (m.status() !== "NoError") throw Error("Couleur ouverte");
    sum += m.volume();
    const id = i + 2;
    materials +=
      '<base name="Pâte ' + id + '" displaycolor="' + palette[c] + 'FF"/>';
    objects +=
      '<object id="' +
      id +
      '" type="model" pid="1" pindex="' +
      i +
      '">' +
      meshData(keep(m.translate(delta))).xml +
      "</object>";
    components += '<component objectid="' + id + '"/>';
    meta +=
      '<part id="' +
      id +
      '" subtype="normal_part"><metadata key="name" value="Pâte ' +
      id +
      '"/><metadata key="extruder" value="' +
      slots[c] +
      '"/></part>';
    i++;
  }
  if (Math.abs(sum - all.volume()) > 0.01) throw Error("Volumes incompatibles");
  const mf = zipSync(
    {
      "[Content_Types].xml": strToU8(
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="model" ContentType="application/vnd.ms-package.3dmanufacturing-3dmodel+xml"/><Default Extension="config" ContentType="application/xml"/></Types>',
      ),
      "_rels/.rels": strToU8(
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Target="/3D/3dmodel.model" Id="rel0" Type="http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel"/></Relationships>',
      ),
      "3D/3dmodel.model": strToU8(
        '<model unit="millimeter" xml:lang="fr-FR" xmlns="http://schemas.microsoft.com/3dmanufacturing/core/2015/02"><resources><basematerials id="1">' +
          materials +
          "</basematerials>" +
          objects +
          '<object id="20" type="model"><components>' +
          components +
          '</components></object></resources><build><item objectid="20"/></build></model>',
      ),
      "Metadata/model_settings.config": strToU8(
        '<config><object id="20">' + meta + "</object></config>",
      ),
    },
    { level: 2 },
  );
  return {
    mf,
    stl,
    support,
    minJoint,
    volume: solid.volume(),
    dims: box.max.map((x, i) => x - box.min[i]),
    colors: [...colors.keys()],
  };
}
// Le maillage OpenCascade sépare les sommets aux frontières des faces.
// Rétablir une topologie commune avant le contrôle d'étanchéité.
export function packageCAD(
  lib: ManifoldToplevel,
  meshes: { vertices: number[]; triangles: number[] }[],
  tints: number[],
) {
  const trash: Manifold[] = [];
  function keep(m: Manifold) {
    trash.push(m);
    return m;
  }
  try {
    const colors = new Map<number, Manifold>();
    let all: Manifold | undefined;
    for (const [i, raw] of meshes.entries()) {
      const mesh = new lib.Mesh({
        numProp: 3,
        vertProperties: new Float32Array(raw.vertices),
        triVerts: new Uint32Array(raw.triangles),
      }).merge(0.0001);
      const m = keep(new lib.Manifold(mesh));
      if (m.status() !== "NoError" || m.volume() <= 0)
        throw Error("Corps ouvert. Vérifiez le solide " + (i + 1));
      const c = tints[i] ?? 0;
      const part = all ? keep(m.subtract(all)) : m;
      if (part.volume() > 1e-6)
        colors.set(c, colors.has(c) ? keep(colors.get(c)!.add(part)) : part);
      all = all ? keep(all.add(m)) : m;
    }
    if (!all || all.status() !== "NoError") throw Error("Union impossible");
    return packageSolids(
      all,
      colors,
      palette.map((_, i) => i + 1),
      Infinity,
      keep,
    );
  } finally {
    trash.reverse().forEach((m) => m.delete());
  }
}
