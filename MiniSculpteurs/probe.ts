import { start } from "./model";
import { native } from "./store";
import { Directory, Encoding, Filesystem } from "@capacitor/filesystem";
export function probe() {
  if (!native) return;
  const w = new Worker(new URL("./worker.ts", import.meta.url), {
    type: "module",
  });
  function done(data: string) {
    w.terminate();
    void Filesystem.writeFile({
      path: "mini-test.txt",
      data,
      directory: Directory.Cache,
      encoding: Encoding.UTF8,
    }).catch(() => {});
  }
  w.onerror = (e) => done("Worker " + e.message);
  w.onmessage = ({ data }) =>
    done(
      data.mf?.length > 500 &&
        data.stl?.length > 500 &&
        data.colors.length === 3 &&
        document.querySelectorAll("button").length >= 6
        ? "OK WKWebView, Worker et Manifold"
        : String(data.error),
    );
  w.postMessage(start());
}
