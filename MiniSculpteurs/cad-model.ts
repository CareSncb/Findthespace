export const family = {
  block: "Bloc",
  cylinder: "Cylindre",
  ball: "Sphère",
  polygon: "Prisme",
  slot: "Oblong",
  ring: "Tube",
  cone: "Cône tronqué",
  sketch: "Esquisse extrudée",
  twist: "Torsion",
  revolve: "Révolution",
  loft: "Lissage",
  sweep: "Balayage",
  spring: "Ressort",
  thread: "Filet hélicoïdal",
  gear: "Roue dentée",
  hole: "Perçage étagé",
  step: "Import STEP",
  fillet: "Congé",
  chamfer: "Chanfrein",
  shell: "Coque",
  draft: "Dépouille",
  split: "Coupe",
  move: "Déplacement",
  mirror: "Miroir",
  linear: "Réseau linéaire",
  polar: "Réseau circulaire",
  scale: "Échelle",
  position: "Positionner un corps",
  mate: "Aligner deux corps",
  combine: "Combiner deux corps",
  drill: "Percer au point",
};
export type Kind = keyof typeof family;
export const modes = [
  "Union",
  "Retrait",
  "Intersection",
  "Corps séparé",
] as const;
export type XY = [number, number];
export type Op = {
  kind: Kind;
  off?: boolean;
  mode: number;
  fields: Record<string, string>;
  points: XY[];
  source?: string;
};
export type Design = {
  name: string;
  params: string;
  ops: Op[];
  tints?: number[];
};
export const labels: Record<string, string> = {
  w: "Largeur",
  d: "Profondeur",
  h: "Hauteur",
  r: "Rayon",
  r2: "Rayon haut",
  round: "Rayon des coins",
  n: "Nombre",
  thick: "Épaisseur",
  offset: "Décalage",
  angle: "Angle °",
  edge: "Arêtes",
  open: "Face ouverte",
  plane: "Plan",
  side: "Côté",
  bore: "Alésage Ø",
  pitch: "Pas",
  wire: "Fil Ø",
  head: "Lamage Ø",
  depth: "Profondeur lamage",
  hole: "Trou Ø",
  tooth: "Hauteur dent",
  x: "X",
  y: "Y",
  z: "Z",
  rx: "Rotation X °",
  ry: "Rotation Y °",
  rz: "Rotation Z °",
  repeat: "Occurrences",
  circle: "Rayon du réseau",
  dx: "Pas X",
  dy: "Pas Y",
  dz: "Pas Z",
  factor: "Facteur",
  path: "Profil",
  radius: "Rayon de courbure",
  spread: "Ouverture °",
  shape: "Section haute",
  curve: "Tracé",
  tilt: "Décalage en X",
  start: "Rayon de départ",
  end: "Rayon final",
  line: "Axe",
  bottom: "Base",
  type: "Construction",
  part: "Corps mobile",
  ref: "Corps de référence",
  joint: "Alignement",
  gap: "Jeu axial",
  join: "Combinaison",
  nx: "Normale X",
  ny: "Normale Y",
  nz: "Normale Z",
};
export const choices: Record<string, string[]> = {
  joint: [
    "Centres",
    "Au-dessus",
    "En dessous",
    "À droite",
    "À gauche",
    "Devant",
    "Derrière",
  ],
  join: ["Union", "Retirer le mobile", "Intersection"],
  edge: [
    "Toutes",
    "Verticales",
    "Dessus",
    "Dessous",
    "Parallèles à X",
    "Parallèles à Y",
  ],
  open: ["Dessus", "Dessous", "Gauche", "Droite", "Avant", "Arrière"],
  plane: ["XY", "XZ", "YZ"],
  side: ["Positif", "Négatif"],
  shape: ["Cercle", "Rectangle"],
  curve: ["Segments", "Bézier"],
  line: ["Z", "X", "Y"],
  type: ["Lisse", "Réglé"],
};
export const defaults: Record<Kind, Record<string, number>> = {
  block: { w: 60, d: 40, h: 8, round: 3 },
  cylinder: { r: 12, h: 20 },
  ball: { r: 12 },
  polygon: { r: 14, n: 6, h: 10 },
  slot: { w: 25, d: 8, h: 20 },
  ring: { r: 12, thick: 2, h: 20 },
  cone: { r: 16, r2: 8, h: 24 },
  sketch: { curve: 0, offset: 0, h: 12 },
  twist: { r: 16, n: 6, h: 36, angle: 75 },
  revolve: { curve: 0, angle: 360 },
  loft: { w: 40, d: 30, round: 4, shape: 0, r2: 10, h: 30, tilt: 0, type: 0 },
  sweep: { r: 3, w: 25, d: 8, h: 40 },
  spring: { r: 10, pitch: 6, n: 5, wire: 2 },
  thread: { r: 9, pitch: 4, n: 5, tooth: 1.2 },
  gear: { r: 22, n: 24, tooth: 2, h: 7, bore: 8 },
  hole: { hole: 5, head: 10, depth: 3, h: 10 },
  step: {},
  fillet: { r: 1, edge: 1 },
  chamfer: { r: 1, edge: 2 },
  shell: { thick: 2, open: 0 },
  draft: { angle: 3, line: 0 },
  split: { plane: 0, offset: 3, side: 0 },
  move: { x: 0, y: 0, z: 0, rx: 0, ry: 0, rz: 0 },
  mirror: { plane: 2, offset: 0 },
  linear: { n: 3, dx: 65, dy: 0, dz: 0 },
  polar: { n: 4, spread: 360, x: 0, y: 0 },
  scale: { factor: 1.2 },
  position: { part: 1, x: 10, y: 0, z: 0, rx: 0, ry: 0, rz: 0 },
  mate: { part: 2, ref: 1, joint: 1, gap: 0 },
  combine: { part: 2, ref: 1, join: 0 },
  drill: { hole: 5, h: 12, x: 0, y: 0, z: 8, nx: 0, ny: 0, nz: 1 },
};
export const creates = (k: Kind) =>
  Object.keys(family).indexOf(k) < Object.keys(family).indexOf("fillet");
export function feature(
  kind: Kind,
  values: Record<string, string | number> = {},
  mode = kind === "hole" ? 1 : 0,
): Op {
  const fields = Object.fromEntries(
    Object.entries({
      ...defaults[kind],
      ...(creates(kind)
        ? {
            x: 0,
            y: 0,
            z: 0,
            rx: 0,
            ry: 0,
            rz: 0,
            repeat: 1,
            circle: 0,
            dx: 0,
            dy: 0,
            dz: 0,
          }
        : {}),
      ...values,
    }).map(([k, v]) => [k, String(v)]),
  );
  return {
    kind,
    fields,
    mode,
    points:
      kind === "revolve"
        ? [
            [5, 0],
            [16, 0],
            [12, 18],
            [8, 22],
            [5, 22],
          ]
        : [
            [-16, -12],
            [10, -12],
            [18, 0],
            [6, 14],
            [-16, 10],
          ],
  };
}
export function example(index = 0): Design {
  const op = feature;
  const all: Design[] = [
    {
      name: "Bride réglable",
      params: "rayon = 32\nhauteur = 8\njeu = 0.3\nvis = 5 + jeu",
      ops: [
        op("cylinder", { r: "rayon", h: "hauteur" }),
        op("chamfer", { r: 1 }),
        op("ring", { z: "hauteur - 1", h: 13, r: 16, thick: 7 }),
        op("cylinder", { r: 9, h: 30, z: -1 }, 1),
        op("hole", {
          repeat: 6,
          circle: "rayon - 8",
          h: "hauteur + 1",
          z: -1,
          hole: "vis",
        }),
      ],
    },
    {
      name: "Boîtier",
      params: "largeur = 68\nparoi = 2",
      ops: [
        op("block", { w: "largeur", h: 25, round: 6 }),
        op("shell", { thick: "paroi" }),
        op("slot", { w: 22, d: 7, rx: 90, z: 12, y: -14 }, 1),
      ],
    },
    {
      name: "Turbine",
      params: "pales = 9",
      ops: [
        op("ring", { h: 22, r: 12, thick: 8 }),
        op("block", {
          w: 24,
          d: 3,
          round: 1,
          h: 18,
          repeat: "pales",
          circle: 21,
          rz: 18,
        }),
      ],
    },
    {
      name: "Vase torsadé",
      params: "angle = 95",
      ops: [
        op("twist", { angle: "angle", h: 65, r: 24 }),
        op("twist", { angle: "angle", h: 65, r: 21, z: 3 }, 1),
      ],
    },
    { name: "Nouveau projet", params: "jeu = 0.25", ops: [] },
    {
      name: "Socle à suspendre",
      params: "rayon = 32\ncordon = 5",
      tints: [5],
      ops: [
        op("cylinder", { r: "rayon", h: 3 }),
        op("chamfer", { r: 0.6 }),
        op("cylinder", { r: "cordon/2", x: "rayon-5", z: -1, h: 5 }, 1),
      ],
    },
  ];
  return all[index];
}
// Grammaire limitée aux nombres, variables et quatre opérations. Aucun code dynamique.
export function numberOf(code: string, vars: Map<string, number>) {
  const src = code.replaceAll(",", ".").trim();
  if (!src || src.length > 120) throw Error("Cote vide ou trop longue");
  let i = 0;
  function take(token: string) {
    while (src[i] === " ") i++;
    if (src[i] === token) {
      i++;
      return true;
    }
    return false;
  }
  function atom(): number {
    if (take("-")) return -atom();
    if (take("+")) return atom();
    if (take("(")) {
      const x = sum();
      if (!take(")")) throw Error("Parenthèse manquante");
      return x;
    }
    const s = src
      .slice(i)
      .match(/^(?:[0-9]+\.?[0-9]*|\.[0-9]+|[a-zA-Z_]\w*)/)?.[0];
    if (!s) throw Error("Expression invalide");
    i += s.length;
    const n = vars.get(s) ?? Number(s);
    if (!Number.isFinite(n)) throw Error("Paramètre inconnu « " + s + " »");
    return n;
  }
  function product() {
    let x = atom();
    while (true) {
      if (take("*")) x *= atom();
      else if (take("/")) x /= atom();
      else return x;
    }
  }
  function sum() {
    let x = product();
    while (true) {
      if (take("+")) x += product();
      else if (take("-")) x -= product();
      else return x;
    }
  }
  const result = sum();
  if (i !== src.length || !Number.isFinite(result) || Math.abs(result) > 10000)
    throw Error("Vérifier la cote « " + code + " »");
  return result;
}
export function parameters(src: string) {
  const vars = new Map([["pi", Math.PI]]);
  for (const line of src.split("\n")) {
    if (!line.trim()) continue;
    const m = line.match(/^\s*([A-Za-z_]\w*)\s*=\s*(.+)$/);
    if (!m || vars.has(m[1]))
      throw Error("Paramètre à corriger « " + line + " »");
    vars.set(m[1], numberOf(m[2], vars));
  }
  return vars;
}
export function validateDesign(d: Design) {
  if (
    !d ||
    typeof d.name !== "string" ||
    typeof d.params !== "string" ||
    (d.tints !== undefined &&
      (!Array.isArray(d.tints) ||
        d.tints.some(
          (n) => n != null && (!Number.isInteger(n) || n < 0 || n > 8),
        ))) ||
    !Array.isArray(d.ops) ||
    d.ops.length > 150
  )
    throw Error("Projet incompatible");
  for (const o of d.ops) {
    if (
      !Object.hasOwn(family, o.kind) ||
      !modes[o.mode] ||
      !Array.isArray(o.points) ||
      o.points.length > 100 ||
      !o.points.every(
        (p) =>
          Array.isArray(p) &&
          p.length === 2 &&
          p.every((x) => Number.isFinite(x) && Math.abs(x) <= 10000),
      ) ||
      !Object.values(o.fields).every((x) => typeof x === "string") ||
      (o.kind === "step" && typeof o.source !== "string")
    )
      throw Error("Opération incompatible");
  }
  return d;
}
