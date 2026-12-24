import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { useEffect, useMemo, useRef, useState } from "react";
import { SphereGeometry, Group, DoubleSide } from "three";
import {
  layout,
  point,
  palette,
  type Shape,
  type Toy,
  type Part,
} from "./model";
export const limit = (v: number, l: number, h: number) =>
  Math.max(l, Math.min(v, h));
function Clay({ sh, selected }: { sh: Shape; selected: boolean }) {
  const key = JSON.stringify(sh);
  const geo = useMemo(() => {
    const cut = sh.p.hole ? Math.asin(0.36) : 0;
    const g = new SphereGeometry(
        1,
        32,
        24,
        0,
        Math.PI * 2,
        cut,
        Math.PI - 2 * cut,
      ),
      a = g.attributes.position;
    if (cut) {
      const idx = Array.from(g.index!.array);
      for (let j = 0; j < 32; j++) {
        const k = j + 24 * 33;
        idx.push(j, k, j + 1, k, k + 1, j + 1);
      }
      g.setIndex(idx);
    }
    for (let i = 0; i < a.count; i++)
      a.setXYZ(i, ...point(sh, [a.getX(i), a.getY(i), a.getZ(i)]));
    g.computeVertexNormals();
    return g;
  }, [key]);
  useEffect(() => () => geo.dispose(), [geo]);
  return (
    <mesh geometry={geo}>
      <meshStandardMaterial
        side={DoubleSide}
        color={palette[sh.p.c]}
        roughness={0.73}
        emissive={selected ? "#382820" : "black"}
      />
    </mesh>
  );
}
function Stage({
  toy,
  yaw,
  zoom,
  spin,
  id,
}: {
  toy: Toy;
  yaw: number;
  zoom: number;
  spin: boolean;
  id: number;
}) {
  const ref = useRef<Group>(null),
    { size, camera, setDpr } = useThree();
  const shapes = useMemo(() => layout(toy), [toy.parts]);
  const slow = useRef(0);
  useFrame((_, dt) => {
    if (spin && ref.current) ref.current.rotation.z += dt;
    if (dt > 0.026 && ++slow.current === 30) setDpr(1);
  });
  useEffect(() => {
    camera.zoom = (Math.min(size.width, size.height) / 82) * zoom;
    camera.updateProjectionMatrix();
  }, [camera, size, zoom]);
  return (
    <>
      <hemisphereLight args={["#fff8ea", "#ffcbb3", 1.8]} />
      <directionalLight position={[-45, 70, 65]} intensity={2.25} />
      <directionalLight
        position={[30, 60, -45]}
        intensity={2.5}
        color="#ffeaf5"
      />
      <group rotation={[-Math.PI / 2 + 0.18, 0, 0]}>
        <group ref={ref} rotation={[0, 0, yaw]}>
          <group position={[0, 0, -29]}>
            <mesh rotation={[Math.PI / 2, 0, 0]} position={[0, 0, 1.9]}>
              <cylinderGeometry args={[23, 24, 4, 64]} />
              <meshStandardMaterial
                color={palette[toy.parts[0]?.c] || "#fff"}
              />
            </mesh>
            {shapes.map((sh, i) => (
              <Clay key={i} sh={sh} selected={!spin && sh.id === id} />
            ))}
          </group>
        </group>
      </group>
    </>
  );
}
function project(toy: Toy, yaw: number) {
  return layout(toy)
    .map(({ o: [x, y, z], d, id, p }) => {
      const u = x * Math.sin(yaw) + y * Math.cos(yaw);
      return {
        x: x * Math.cos(yaw) - y * Math.sin(yaw),
        y: (29 - z) * 0.984 + u * 0.179,
        depth: -u + 0.18 * z,
        d,
        id,
        p,
      };
    })
    .sort((a, b) => a.depth - b.depth);
}
export function Thumb({
  toy,
  yaw = 0,
  zoom = 1,
}: {
  toy: Toy;
  yaw?: number;
  zoom?: number;
}) {
  return (
    <svg viewBox="-41 -41 82 82" aria-hidden>
      <g transform={"scale(" + zoom + ")"}>
        <ellipse
          cx="0"
          cy="27"
          rx="23"
          ry="5"
          fill={palette[toy.parts[0]?.c] || "#fff"}
        />
        {project(toy, yaw).map(({ x, y, d, p }, i) => (
          <g key={i}>
            <ellipse
              cx={x}
              cy={y}
              rx={d[0]}
              ry={d[2]}
              fill={palette[p.c]}
              stroke="#382c5220"
              strokeWidth=".5"
            />
            <ellipse
              cx={x - d[0] * 0.27}
              cy={y - d[2] * 0.49}
              rx={d[0] * 0.38}
              ry={d[2] * 0.22}
              fill="#ffffff38"
            />
          </g>
        ))}
      </g>
    </svg>
  );
}
export type View = { yaw: number; zoom: number };
type Props = {
  toy: Toy;
  id: number;
  pick: (i: number) => void;
  edit: (i: number, p: Partial<Part>, merge?: boolean) => void;
  remove: (i: number) => void;
  view: View;
  turn: (v: View) => void;
  spin?: boolean;
  brush: number;
  paint: number;
};
const gl = !!document.createElement("canvas").getContext("webgl2");
export function Scene({
  toy,
  id,
  pick,
  edit,
  remove,
  view,
  turn,
  spin = false,
  brush,
  paint,
}: Props) {
  const [lost, lose] = useState(false),
    [version, bump] = useState(0);
  const pointers = useRef(new Map<number, number[]>()).current;
  const gesture = useRef({ index: -1, moved: false, sign: 1 });
  const { yaw, zoom } = view;
  useEffect(() => {
    const recover = () => {
      lose(true);
      setTimeout(() => {
        bump((v) => v + 1);
        lose(false);
      }, 1200);
    };
    window.addEventListener("memorywarning", recover);
    return () => window.removeEventListener("memorywarning", recover);
  }, []);
  return (
    <div
      className="scene"
      onPointerDown={(e) => {
        if (spin) return;
        e.currentTarget.setPointerCapture(e.pointerId);
        pointers.set(e.pointerId, [e.clientX, e.clientY]);
        if (pointers.size !== 1) return;
        const b = e.currentTarget.getBoundingClientRect(),
          s = (Math.min(b.width, b.height) / 82) * zoom;
        const x = (e.clientX - b.left - b.width / 2) / s,
          y = (e.clientY - b.top - b.height / 2) / s;
        const hit = project(toy, yaw)
          .reverse()
          .find(
            (h) =>
              ((x - h.x) / Math.max(3, h.d[0])) ** 2 +
                ((y - h.y) / Math.max(3, h.d[2])) ** 2 <=
              1.15,
          );
        const index = hit?.id ?? -1;
        gesture.current = {
          index,
          moved: false,
          sign: hit?.p.mirror && hit.x < 0 ? -1 : 1,
        };
        pick(index);
        if (hit && paint >= 0) edit(index, { c: paint });
        if (hit && brush)
          edit(index, {
            brush: [
              ...(hit.p.brush || []).slice(-9),
              [(x - hit.x) / hit.d[0], (hit.y - y) / hit.d[2], brush * 0.22],
            ],
          });
      }}
      onPointerMove={(e) => {
        const old = pointers.get(e.pointerId);
        if (!old) return;
        const dx = e.clientX - old[0],
          dy = e.clientY - old[1];
        if (!dx && !dy) return;
        const other = [...pointers].find(([k]) => k !== e.pointerId)?.[1];
        pointers.set(e.pointerId, [e.clientX, e.clientY]);
        const { index, moved } = gesture.current,
          p = toy.parts[index];
        if (other) {
          const [x, y] = [old[0] - other[0], old[1] - other[1]],
            f = Math.hypot(x + dx, y + dy) / Math.max(1, Math.hypot(x, y));
          if (p)
            edit(
              index,
              {
                s: p.s.map((t) => limit(t * f, 0.55, 1.55)) as Part["s"],
                r: p.r + Math.atan2(y + dy, x + dx) - Math.atan2(y, x),
              },
              moved,
            );
          else turn({ yaw, zoom: limit(zoom * f, 0.55, 2) });
        } else if (index > 0 && !brush && paint < 0)
          edit(
            index,
            {
              a: p.a + dx * 0.012 * gesture.current.sign,
              b: limit(p.b - dy * 0.012, -1.57, 1.57),
            },
            moved,
          );
        else if (index <= 0) turn({ zoom, yaw: yaw + dx * 0.012 });
        gesture.current.moved = true;
      }}
      onPointerCancel={() => pointers.clear()}
      onPointerUp={(e) => {
        pointers.delete(e.pointerId);
        if (
          gesture.current.moved &&
          document.elementFromPoint(e.clientX, e.clientY)?.closest("[data-bin]")
        )
          remove(gesture.current.index);
      }}
    >
      {gl && !lost ? (
        <Canvas
          key={version}
          orthographic
          camera={{ position: [0, 0, 160], near: 0.1, far: 400 }}
          dpr={[1, 1.7]}
          onCreated={({ gl }) => {
            gl.domElement.addEventListener("webglcontextlost", (e) => {
              e.preventDefault();
              lose(true);
              setTimeout(() => {
                bump((v) => v + 1);
                lose(false);
              }, 1500);
            });
          }}
        >
          <Stage toy={toy} yaw={yaw} zoom={zoom} spin={spin} id={id} />
        </Canvas>
      ) : (
        <Thumb toy={toy} yaw={yaw} zoom={zoom} />
      )}
      {toy.name && <strong className="plaque">{toy.name}</strong>}
    </div>
  );
}
