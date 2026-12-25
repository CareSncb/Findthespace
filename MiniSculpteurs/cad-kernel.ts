import * as R from "replicad";
import {
  family,
  numberOf,
  parameters,
  creates,
  validateDesign,
  type Design,
  type Op,
  type XY,
} from "./cad-model";
type Body = R.Shape3D;
type D = Record<string, number>;
const planes = ["XY", "XZ", "YZ"] as const;
const axes = ["Z", "X", "Y"] as const;
function trace(points: XY[], smooth = false) {
  if (points.length < 3) throw Error("Ajoutez trois points au minimum");
  const pen = R.draw(points[0]);
  for (let i = 1; i < points.length; i++) {
    if (smooth && i + 1 < points.length) {
      pen.quadraticBezierCurveTo(points[i + 1], points[i]);
      i++;
    } else pen.lineTo(points[i]);
  }
  return pen.close();
}
function rotate(body: Body, p: D) {
  for (const axis of ["X", "Y", "Z"] as const) {
    const a = p["r" + axis.toLowerCase()];
    if (a) body = body.rotate(a, [0, 0, 0], axis);
  }
  return body;
}
async function createBody(o: Op, p: D): Promise<Body> {
  const { r, r2, w, h, d, round, n, angle, pitch, wire, tooth } = p;
  switch (o.kind) {
    case "block":
      return R.sketchRoundedRectangle(w, d, round).extrude(h);
    case "cylinder":
      return R.makeCylinder(r, h);
    case "ball":
      return R.makeSphere(r);
    case "ring":
      return R.makeCylinder(r, h).cut(
        R.makeCylinder(r - p.thick, h + 2, [0, 0, -1]),
      );
    case "slot":
      return R.sketchRoundedRectangle(w, d, Math.min(w, d) / 2 - 0.001).extrude(
        h,
      );
    case "polygon":
      return R.sketchPolysides(r, n).extrude(h);
    case "cone":
      return R.sketchCircle(r).loftWith(R.sketchCircle(r2, { origin: h }), {
        ruled: true,
      });
    case "twist":
      return R.sketchPolysides(r, n).extrude(h, { twistAngle: angle });
    case "hole": {
      if (p.depth > h || p.head < p.hole)
        throw Error("Vérifier diamètre et profondeur du lamage");
      const cut = R.makeCylinder(p.hole / 2, h);
      return p.depth
        ? cut.fuse(R.makeCylinder(p.head / 2, p.depth, [0, 0, h - p.depth]))
        : cut;
    }
    case "gear": {
      const pts: XY[] = [];
      for (let i = 0; i < n; i++)
        for (const [t, dr] of [
          [0, 0],
          [0.18, 0],
          [0.33, tooth],
          [0.67, tooth],
          [0.82, 0],
        ]) {
          const a = ((i + t) * Math.PI * 2) / n;
          pts.push([(r + dr) * Math.cos(a), (r + dr) * Math.sin(a)]);
        }
      const body = trace(pts).sketchOnPlane("XY").extrude(h).asShape3D();
      return p.bore
        ? body.cut(R.makeCylinder(p.bore / 2, h + 2, [0, 0, -1]))
        : body;
    }
    case "sketch": {
      const profile = trace(o.points, !!p.curve);
      return (p.offset ? profile.offset(p.offset) : profile)
        .sketchOnPlane("XY")
        .extrude(h)
        .asShape3D();
    }
    case "revolve":
      return trace(o.points, !!p.curve)
        .sketchOnPlane("XZ")
        .revolve("Z", { origin: [0, 0, 0], angle })
        .asShape3D();
    case "loft": {
      const config: R.Point = [p.tilt, 0, h];
      const top = p.shape
        ? R.sketchRectangle(2 * r2, 2 * r2, { origin: config })
        : R.sketchCircle(r2, { origin: config });
      return R.sketchRoundedRectangle(w, d, round).loftWith(top, {
        ruled: !!p.type,
      });
    }
    case "sweep": {
      const edge = R.makeBezierCurve([
        [0, 0, 0],
        [0, 0, h * 0.5],
        [w, d, h * 0.5],
        [w, d, h],
      ]);
      return new R.Sketch(R.assembleWire([edge])).sweepSketch((plane) =>
        R.sketchCircle(r, { plane }),
      );
    }
    case "spring":
    case "thread": {
      const thread = o.kind === "thread";
      if (pitch <= (thread ? tooth : wire))
        throw Error("Augmentez le pas pour séparer les spires");
      const path = new R.Sketch(R.makeHelix(pitch, pitch * n, r));
      const coil = path.sweepSketch(
        (plane) => R.sketchCircle((thread ? tooth : wire) / 2, { plane }),
        { frenet: true },
      );
      return thread ? R.makeCylinder(r, n * pitch).fuse(coil) : coil;
    }
    case "step": {
      const file = new Blob([
        Uint8Array.from(atob(o.source!), (v) => v.charCodeAt(0)),
      ]);
      return (await R.importSTEP(file)).asShape3D();
    }
    default:
      throw Error("Choisissez un volume de base");
  }
}
function modify(b: Body, o: Op, p: D) {
  const plane = planes[p.plane];
  const filter = (f: R.EdgeFinder) =>
    [
      () => f,
      () => f.inDirection("Z"),
      () => f.when(R.topMost(b)),
      () => f.when(R.bottomMost(b)),
      () => f.inDirection("X"),
      () => f.inDirection("Y"),
    ][p.edge]();
  switch (o.kind) {
    case "drill": {
      const n = new R.Vector([p.nx, p.ny, p.nz]).normalized();
      const point = new R.Vector([p.x, p.y, p.z]);
      const result = b.cut(
        R.makeCylinder(
          p.hole / 2,
          p.h + 0.1,
          point.add(n.multiply(0.1)),
          n.multiply(-1),
        ),
      );
      if (Math.abs(R.measureVolume(b) - R.measureVolume(result)) < 1e-6)
        throw Error("Le foret ne touche pas la pièce");
      return result;
    }
    case "position":
    case "mate":
    case "combine": {
      const solids = b.solids;
      const i = p.part - 1,
        j = p.ref - 1;
      const a = solids[i],
        reference = solids[j];
      if (!a || (o.kind !== "position" && (!reference || i === j)))
        throw Error("Vérifier les numéros des corps");
      let moved: Body;
      if (o.kind === "position") {
        const center = a.boundingBox.center;
        moved = rotate(
          a.clone().translate(-center[0], -center[1], -center[2]),
          p,
        )
          .translate(center)
          .translate(p.x, p.y, p.z);
      } else if (o.kind === "mate") {
        const mobile = a.boundingBox,
          base = reference.boundingBox;
        const delta = base.center.map((v, k) => v - mobile.center[k]) as [
          number,
          number,
          number,
        ];
        if (p.joint) {
          const axis = [0, 2, 2, 0, 0, 1, 1][p.joint];
          const side = [0, 1, -1, 1, -1, -1, 1][p.joint];
          delta[axis] +=
            side *
            ((mobile.bounds[1][axis] -
              mobile.bounds[0][axis] +
              base.bounds[1][axis] -
              base.bounds[0][axis]) /
              2 +
              p.gap);
        }
        moved = a.clone().translate(delta);
      } else {
        moved =
          p.join === 1
            ? reference.cut(a)
            : p.join === 2
              ? reference.intersect(a)
              : reference.fuse(a);
        if (!moved.solids.length) throw Error("Combinaison vide");
      }
      const result: Body[] = solids.slice();
      result[i] = moved;
      if (o.kind === "combine") result.splice(j, 1);
      return result.length === 1
        ? result[0]
        : R.makeCompound(result).asShape3D();
    }
    case "fillet":
      return b.fillet(p.r, filter);
    case "chamfer":
      return b.chamfer(p.r, filter);
    case "shell":
      return b.shell(p.thick, (f) =>
        f.when(
          [
            R.topMost,
            R.bottomMost,
            R.leftMost,
            R.rightMost,
            R.frontMost,
            R.backMost,
          ][p.open](b),
        ),
      );
    case "draft": {
      const axis = axes[p.line];
      return b.draft(
        p.angle,
        (f) =>
          f.when(
            ({ normal }) =>
              !!normal &&
              Math.abs(
                normal.dot(
                  new R.Vector(
                    axis === "Z"
                      ? [0, 0, 1]
                      : axis === "Y"
                        ? [0, 1, 0]
                        : [1, 0, 0],
                  ),
                ),
              ) < 1e-5,
          ),
        planes[p.line === 1 ? 2 : p.line === 2 ? 1 : 0],
      );
    }
    case "split": {
      const out = b.split(plane, p.offset)[p.side ? "negative" : "positive"];
      if (!out) throw Error("Le plan ne traverse pas le solide");
      return out;
    }
    case "mirror":
      return b.mirror(plane, [p.offset, p.offset, p.offset]);
    case "move":
      return rotate(b, p).translate(p.x, p.y, p.z);
    case "scale":
      return b.scale(p.factor, [0, 0, 0]);
    case "linear":
    case "polar": {
      const copies = Array.from({ length: p.n }, (_, i) =>
        o.kind === "polar"
          ? b
              .clone()
              .rotate(
                (i * p.spread) / (Math.abs(p.spread) === 360 ? p.n : p.n - 1),
                [p.x, p.y, 0],
                "Z",
              )
          : b.clone().translate(p.dx * i, p.dy * i, p.dz * i),
      );
      return R.makeCompound(copies).asShape3D();
    }
    default:
      throw Error("Opération invalide");
  }
}
function check(p: D, o: Op) {
  for (const k of [
    "r",
    "w",
    "d",
    "h",
    "r2",
    "pitch",
    "thick",
    "hole",
    "wire",
    "factor",
    "tooth",
  ])
    if (k in p && p[k] <= 0) throw Error("Dimensions positives requises");
  if (
    p.n !== undefined &&
    (!Number.isInteger(p.n) ||
      p.n < (["gear", "twist", "polygon"].includes(o.kind) ? 3 : 2) ||
      p.n > 80)
  )
    throw Error("Nombre entier requis, 80 maximum");
  if (
    p.repeat !== undefined &&
    (!Number.isInteger(p.repeat) || p.repeat < 1 || p.repeat > 48)
  )
    throw Error("Entre 1 et 48 occurrences");
  if (p.repeat > 1 && !p.dx && !p.dy && !p.dz && !p.circle)
    throw Error("Donnez un rayon ou un pas au réseau");
  if (
    p.round < 0 ||
    p.round >= Math.min(p.w, p.d) / 2 ||
    p.depth < 0 ||
    p.bore < 0
  )
    throw Error("Cotes incompatibles");
}
export async function buildModel(doc: Design) {
  validateDesign(doc);
  const params = parameters(doc.params);
  let b: Body | undefined;
  let cost = 0;
  for (const [idx, o] of doc.ops.entries()) {
    if (o.off) continue;
    try {
      const p = Object.fromEntries(
        Object.entries(o.fields).map(([k, v]) => [k, numberOf(v, params)]),
      );
      check(p, o);
      if (creates(o.kind)) {
        if ((cost += p.repeat) > 240) throw Error("Trop de répétitions");
        if (!b && (o.mode === 1 || o.mode === 2))
          throw Error("Créez d’abord un corps");
        const source = rotate(await createBody(o, p), p);
        for (let i = 0; i < p.repeat; i++) {
          const a = p.circle ? (360 * i) / p.repeat : 0,
            tool = source
              .clone()
              .translate(p.circle, 0, 0)
              .rotate(a, [0, 0, 0], "Z")
              .translate(p.x + i * p.dx, p.y + i * p.dy, p.z + i * p.dz);
          if (!b) b = tool;
          else if (o.mode === 0) b = b.fuse(tool);
          else if (o.mode === 1) b = b.cut(tool);
          else if (o.mode === 2) b = b.intersect(tool);
          else b = R.makeCompound([b, tool]).asShape3D();
        }
      } else {
        if (!b) throw Error("Créez d’abord un corps");
        if (["polar", "linear"].includes(o.kind) && b.solids.length * p.n > 120)
          throw Error("Limite de 120 corps");
        b = modify(b, o, p);
      }
      if (!b || !b.solids.length || !(R.measureVolume(b) > 1e-7))
        throw Error("Le résultat est vide ou ouvert");
    } catch (e) {
      throw Error(
        "Étape " +
          (idx + 1) +
          " · " +
          family[o.kind] +
          " — " +
          (e instanceof Error
            ? e.message
            : "géométrie impossible, vérifiez les cotes"),
      );
    }
  }
  if (!b) throw Error("Ajoutez une première forme");
  return b;
}
export function inspect(b: Body) {
  const { vertices, triangles, normals, faceGroups } = b.mesh({
    tolerance: 0.065,
    angularTolerance: 0.22,
  });
  const bounds = b.boundingBox.bounds;
  const stats = R.measureShapeVolumeProperties(b);
  const dims = bounds[1].map((x, i) => x - bounds[0][i]);
  return {
    vertices: new Float32Array(vertices),
    indices: new Uint32Array(triangles),
    normals: new Float32Array(normals),
    faceGroups,
    area: R.measureArea(b),
    volume: stats.volume,
    center: stats.centerOfMass,
    dims,
    bounds,
    count: b.solids.length,
  };
}
export type Result = ReturnType<typeof inspect>;
export async function output(b: Body, ext: string) {
  if (ext === "step") return new Uint8Array(await b.blobSTEP().arrayBuffer());
  if (ext === "svg")
    return new TextEncoder().encode(
      R.drawProjection(b, "top").visible.toSVG(2),
    );
  return new Uint8Array(
    await b
      .blobSTL({ binary: true, tolerance: 0.025, angularTolerance: 0.13 })
      .arrayBuffer(),
  );
}
export function interference(b: Body) {
  const solids = b.solids;
  if (solids.length < 2)
    throw Error("Créez deux corps séparés pour les comparer");
  if (solids.length > 20) throw Error("Analyse limitée à vingt corps");
  const report: string[] = [];
  let min = Infinity;
  for (let i = 0; i < solids.length; i++)
    for (let j = i + 1; j < solids.length; j++) {
      const a = solids[i],
        c = solids[j];
      const dist = R.measureDistanceBetween(a, c);
      min = Math.min(min, dist);
      if (a.boundingBox.isOut(c.boundingBox)) continue;
      const common = a.intersect(c);
      const v = common.solids.length ? R.measureVolume(common) : 0;
      if (v > 0.000001)
        report.push(
          "Corps " + (i + 1) + " et " + (j + 1) + " · " + v.toFixed(3) + " mm³",
        );
    }
  return report.length
    ? "Interférences · " + report.join(" / ")
    : "Aucun chevauchement · distance minimale " + min.toFixed(3) + " mm";
}
