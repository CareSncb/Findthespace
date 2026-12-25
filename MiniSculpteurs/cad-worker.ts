import init from "replicad-opencascadejs";
import ocUrl from "replicad-opencascadejs/wasm?url";
import manifold from "manifold-3d";
import mfUrl from "manifold-3d/manifold.wasm?url";
import { setOC, type Shape3D, measureArea } from "replicad";
import { buildModel, inspect, output, interference } from "./cad-kernel";
import { packageCAD, make } from "./engine";
import type { Toy } from "./model";
import type { Design } from "./cad-model";
async function binary(url: string) {
  const r = await fetch(url);
  if (!r.ok) throw Error("Moteur 3D indisponible");
  return r.arrayBuffer();
}
async function load() {
  setOC(await init({ wasmBinary: await binary(ocUrl) }));
}
const ready = load();
let body: Shape3D | undefined;
let queue = Promise.resolve();
type Request = {
  id: number;
  doc: Design;
  ext?: string;
  toy?: Toy;
  cut?: boolean;
};
async function processModel({ id, doc, ext, toy, cut }: Request) {
  await ready;
  if (!ext) {
    const next = await buildModel(doc);
    if (toy) {
      const wasmBinary = await binary(mfUrl);
      const lib = await manifold({
        locateFile: () => mfUrl,
        ...{ wasmBinary },
      });
      lib.setup();
      const data = make(lib, toy, 36, {
        meshes: next.solids.map((s) =>
          s.mesh({ tolerance: 0.025, angularTolerance: 0.13 }),
        ),
        tints: doc.tints ?? [],
        cut: !!cut,
      });
      postMessage(data, { transfer: [data.mf.buffer, data.stl.buffer] });
      return;
    }
    body?.delete();
    body = next;
    const parts = body.solids.map((s) => ({
      ...inspect(s),
      faces: s.faces.map((f) => ({
        id: f.hashCode,
        area: measureArea(f),
        kind: f.geomType,
      })),
    }));
    const { dims, volume, area, center, bounds } = inspect(body);
    postMessage(
      { id, model: { parts, dims, volume, area, center, bounds } },
      {
        transfer: parts.flatMap((x) => [
          x.vertices.buffer,
          x.indices.buffer,
          x.normals.buffer,
        ]),
      },
    );
    return;
  }
  if (!body) throw Error("Recalculez la pièce");
  if (ext === "analyse") {
    postMessage({ id, analysis: interference(body) });
    return;
  }
  let bytes: Uint8Array;
  if (ext === "3mf" || ext === "stl") {
    const wasmBinary = await binary(mfUrl);
    const lib = await manifold({ locateFile: () => mfUrl, ...{ wasmBinary } });
    lib.setup();
    const pkg = packageCAD(
      lib,
      body.solids.map((s) =>
        s.mesh({ tolerance: 0.025, angularTolerance: 0.13 }),
      ),
      doc.tints ?? [],
    );
    bytes = ext === "3mf" ? pkg.mf : pkg.stl;
  } else bytes = await output(body, ext);
  postMessage({ id, bytes, ext }, { transfer: [bytes.buffer] });
}
self.onmessage = ({ data }: MessageEvent<Request>) => {
  queue = queue
    .then(() => processModel(data))
    .catch((e) => {
      postMessage({
        id: data.id,
        error: e instanceof Error ? e.message : String(e),
      });
    });
};
