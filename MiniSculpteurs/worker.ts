import init from "manifold-3d";
import url from "manifold-3d/manifold.wasm?url";
import { make } from "./engine";
async function load() {
  const response = await fetch(url);
  if (!response.ok) throw Error("Moteur absent");
  const wasmBinary = await response.arrayBuffer();
  const lib = await init({ locateFile: () => url, ...{ wasmBinary } });
  lib.setup();
  return lib;
}
self.onmessage = async (e) => {
  try {
    const result = make(await load(), e.data);
    postMessage(result, { transfer: [result.mf.buffer, result.stl.buffer] });
  } catch (err) {
    postMessage({ error: String(err) });
  }
};
