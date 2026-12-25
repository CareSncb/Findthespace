import { Canvas, useThree, type ThreeEvent } from "@react-three/fiber";
import { useEffect, useMemo, useRef, useState } from "react";
import {
  Box3,
  BufferGeometry,
  BufferAttribute,
  Vector3,
  EdgesGeometry,
  DoubleSide,
} from "three";
import { OrbitControls } from "three/examples/jsm/controls/OrbitControls.js";
import type { Result } from "./cad-kernel";
import { palette, type V } from "./model";
import type { Op, XY } from "./cad-model";
type Solid = Result & { faces: { id: number; area: number; kind: string }[] };
export type Preview = Pick<
  Result,
  "dims" | "area" | "volume" | "bounds" | "center"
> & { parts: Solid[] };
export type Hit = { n: V; pt: V; area?: number; kind?: string; index: number };
function Surface({
  part,
  color,
  pick,
  index,
  wire,
}: {
  part: Solid;
  color: string;
  pick: (h: Hit) => void;
  index: number;
  wire: boolean;
}) {
  const g = useMemo(() => {
    const geo = new BufferGeometry();
    geo.setAttribute("position", new BufferAttribute(part.vertices, 3));
    geo.setAttribute("normal", new BufferAttribute(part.normals, 3));
    geo.setIndex(new BufferAttribute(part.indices, 1));
    return geo;
  }, [part]);
  const edges = useMemo(() => new EdgesGeometry(g, 23), [g]);
  useEffect(
    () => () => {
      g.dispose();
      edges.dispose();
    },
    [g, edges],
  );
  function hit(e: ThreeEvent<MouseEvent>) {
    e.stopPropagation();
    if (e.delta > 5) return;
    const k = (e.faceIndex ?? 0) * 3;
    const face = part.faceGroups.find(
      (f) => k >= f.start && k < f.start + f.count,
    );
    const info = part.faces.find((x) => x.id === face?.faceId);
    pick({
      index,
      n: (e.normal ?? e.face!.normal).clone().normalize().toArray(),
      pt: e.point.toArray(),
      area: info?.area,
      kind: info?.kind,
    });
  }
  return (
    <group>
      <mesh geometry={g} onClick={hit}>
        <meshStandardMaterial
          color={color}
          roughness={0.42}
          metalness={0.12}
          side={DoubleSide}
          wireframe={wire}
        />
      </mesh>
      <lineSegments geometry={edges}>
        <lineBasicMaterial color="#17273c" transparent opacity={0.65} />
      </lineSegments>
    </group>
  );
}
const views: V[] = [
  [1, -1.45, 1.1],
  [0, -0.0001, 1],
  [0, -1, 0],
  [1, 0, 0],
];
export function PrintView({
  parts,
}: {
  parts: NonNullable<ReturnType<typeof import("./engine").make>["preview"]>;
}) {
  const { geos, model } = useMemo(() => {
    const box = new Box3();
    const geos = parts.map((p) => {
      const g = new BufferGeometry();
      g.setAttribute("position", new BufferAttribute(p.positions, 3));
      g.setIndex(new BufferAttribute(p.indices, 1));
      g.computeVertexNormals();
      g.computeBoundingBox();
      box.union(g.boundingBox!);
      return g;
    });
    const model: Pick<Preview, "bounds" | "dims"> = {
      bounds: [box.min.toArray(), box.max.toArray()],
      dims: box.getSize(new Vector3()).toArray(),
    };
    return { geos, model };
  }, [parts]);
  useEffect(() => () => geos.forEach((g) => g.dispose()), [geos]);
  return (
    <div style={{ height: 310, touchAction: "none" }}>
      <Canvas orthographic camera={{ up: [0, 0, 1] }} frameloop="demand">
        <Orbit model={model} view={0} />
        <ambientLight intensity={1.7} />
        <directionalLight position={[20, -30, 45]} intensity={2.2} />
        {geos.map((g, i) => (
          <mesh key={i} geometry={g}>
            <meshStandardMaterial color={palette[parts[i].color]} />
          </mesh>
        ))}
      </Canvas>
    </div>
  );
}
function Orbit({
  model,
  view,
}: {
  model: Pick<Preview, "bounds" | "dims">;
  view: number;
}) {
  const { camera, gl, invalidate, size } = useThree();
  const center = model.bounds[0].map(
    (x, i) => (x + model.bounds[1][i]) / 2,
  ) as V;
  const key = center
    .concat(model.dims)
    .map((v) => v.toFixed(3))
    .join();
  useEffect(() => {
    camera.up.set(0, 0, 1);
    const target = new Vector3(...center);
    const dim = Math.hypot(...model.dims);
    camera.position
      .copy(target)
      .add(new Vector3(...views[view % 4]).normalize().multiplyScalar(dim * 2));
    camera.zoom = (Math.min(size.width, size.height) / dim) * 0.92;
    camera.near = 0.01;
    camera.far = dim * 12;
    camera.updateProjectionMatrix();
    const controls = new OrbitControls(camera, gl.domElement);
    controls.target.copy(target);
    controls.addEventListener("change", () => invalidate());
    controls.update();
    invalidate();
    return () => controls.dispose();
  }, [key, view, size.width, size.height, camera, gl, invalidate]);
  return null;
}
const fmt = (v: number) => Number(v.toFixed(2));
export function Viewport({
  model,
  tints,
  onPick,
  active,
}: {
  model: Preview;
  tints: number[];
  onPick: (h: Hit) => void;
  active: number;
}) {
  const [view, set] = useState(0),
    [wire, mode] = useState(false),
    [hits, mark] = useState<Hit[]>([]);
  const last = hits.at(-1),
    distance =
      hits.length === 2
        ? new Vector3(...hits[0].pt).distanceTo(new Vector3(...hits[1].pt))
        : null;
  useEffect(() => mark([]), [model]);
  return (
    <div className="viewport">
      <Canvas
        orthographic
        dpr={[1, 1.6]}
        frameloop="demand"
        camera={{ up: [0, 0, 1] }}
      >
        <Orbit model={model} view={view} />
        <ambientLight intensity={1.6} />
        <directionalLight position={[20, -30, 45]} intensity={2.2} />
        <directionalLight position={[-30, 15, 12]} intensity={1.2} />
        {model.parts.map((part, i) => (
          <Surface
            key={i}
            part={part}
            wire={wire}
            index={i}
            color={palette[tints[i] ?? 0]}
            pick={(h) => {
              mark(hits.length === 1 ? [hits[0], h] : [h]);
              onPick(h);
            }}
          />
        ))}
        {hits.map((h, i) => (
          <mesh key={i} position={h.pt} renderOrder={4}>
            <sphereGeometry args={[Math.max(...model.dims) * 0.012]} />
            <meshBasicMaterial depthTest={false} color="#ffdb42" />
          </mesh>
        ))}
      </Canvas>
      <div className="viewbar">
        {["Iso", "Haut", "Face", "Droite"].map((s, i) => (
          <button key={i} onClick={() => set(view + 4 - (view % 4) + i)}>
            {s}
          </button>
        ))}
        <button aria-pressed={wire} onClick={() => mode(!wire)}>
          Filaire
        </button>
      </div>
      <div className="metrics">
        <b>{model.dims.map(fmt).join(" × ")} mm</b> · {fmt(model.volume / 1000)}{" "}
        cm³ · {fmt(model.area)} mm²
        <br />
        {last
          ? "Corps " +
            (active + 1) +
            " · " +
            last.pt.map(fmt).join(" / ") +
            " mm" +
            (last.area ? " · Face " + fmt(last.area) + " mm²" : "") +
            (distance !== null ? " · Écart " + fmt(distance) + " mm" : "")
          : "Centre de masse " + model.center.map(fmt).join(" / ") + " mm"}
      </div>
    </div>
  );
}
export function Sketch({ op, change }: { op: Op; change: (p: XY[]) => void }) {
  const svg = useRef<SVGSVGElement>(null);
  const [draft, set] = useState(op.points),
    [idx, pick] = useState(0),
    [snap, grid] = useState(1);
  const drag = useRef(-1);
  useEffect(() => set(op.points), [op.points]);
  const half = Math.max(
    30,
    ...op.points.flat().map((n) => Math.ceil(Math.abs(n) / 10) * 10 + 5),
  );
  function point(e: React.PointerEvent): XY {
    const a = new DOMPoint(e.clientX, e.clientY).matrixTransform(
      svg.current!.getScreenCTM()!.inverse(),
    );
    return [Math.round(a.x / snap) * snap, Math.round(-a.y / snap) * snap];
  }
  const xy = draft[idx];
  const path =
    draft
      .map(
        ([x, y], i) =>
          (i === 0
            ? "M"
            : Number(op.fields.curve) && i % 2 && i < draft.length - 1
              ? "Q"
              : Number(op.fields.curve) && i % 2 === 0
                ? " "
                : "L") +
          x +
          " " +
          -y,
      )
      .join(" ") + "Z";
  return (
    <div className="sketch">
      <svg
        viewBox={[-half, -half, 2 * half, 2 * half].join(" ")}
        ref={svg}
        onPointerDown={(e) => {
          if (e.target !== svg.current) return;
          const next = [...draft, point(e)];
          pick(draft.length);
          change(next);
        }}
        onPointerMove={(e) => {
          if (drag.current !== -1)
            set(draft.map((p, i) => (i === drag.current ? point(e) : p)));
        }}
        onPointerUp={() => {
          if (drag.current !== -1) change(draft);
          drag.current = -1;
        }}
        onPointerCancel={() => {
          drag.current = -1;
          set(op.points);
        }}
      >
        <defs>
          <pattern id="grid" width="5" height="5" patternUnits="userSpaceOnUse">
            <path d="M5 0H0V5" fill="none" stroke="#bed3e0" strokeWidth=".2" />
          </pattern>
        </defs>
        <g pointerEvents="none">
          <rect
            x={-half}
            y={-half}
            width={half * 2}
            height={half * 2}
            fill="url(#grid)"
          />
          <path
            d={"M-" + half + " 0H" + half + " M0 -" + half + "V" + half}
            stroke="#688798"
            strokeWidth=".25"
          />
          <path d={path} fill="#29b89d44" stroke="#098878" strokeWidth=".4" />
        </g>
        {draft.map(([x, y], i) => (
          <circle
            key={i}
            cx={x}
            cy={-y}
            fill={idx === i ? "#fb714d" : "#234459"}
            r={half * 0.052}
            onPointerDown={(e) => {
              drag.current = i;
              pick(i);
              e.currentTarget.setPointerCapture(e.pointerId);
            }}
          />
        ))}
      </svg>
      <div className="strip">
        {xy &&
          ["X", "Y"].map((s, i) => (
            <label key={s}>
              {s}
              <input
                type="number"
                step=".1"
                key={idx + ":" + xy[i]}
                defaultValue={xy[i]}
                onBlur={(e) => {
                  const next = [...draft];
                  next[idx] = [...xy];
                  next[idx][i] = Number(e.target.value);
                  change(next);
                }}
              />
            </label>
          ))}
        <label>
          Pas
          <select value={snap} onChange={(e) => grid(Number(e.target.value))}>
            {[0.1, 1, 5, 10].map((v) => (
              <option key={v}>{v}</option>
            ))}
          </select>
        </label>
        <button
          disabled={draft.length <= 3}
          onClick={() => {
            pick(0);
            change(draft.filter((_, i) => idx !== i));
          }}
        >
          Retirer le point
        </button>
      </div>
    </div>
  );
}
