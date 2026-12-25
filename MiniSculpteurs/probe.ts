import { start } from "./model";
import { example } from "./cad-model";
import { native } from "./store";
import { Directory, Encoding, Filesystem } from "@capacitor/filesystem";
export function probe() {
  if (!native) return;
  if (document.querySelector('meta[name="test-cao"]')) {
    const cad = new Worker(new URL("./cad-worker.ts", import.meta.url), {
      type: "module",
    });
    const doc = example();
    const report = (data: string) => {
      cad.terminate();
      void Filesystem.writeFile({
        path: "mini-cad.txt",
        data,
        directory: Directory.Cache,
        encoding: Encoding.UTF8,
      });
    };
    cad.onerror = (e) => report(e.message || "Erreur de chargement");
    cad.onmessage = ({ data }) => {
      if (data.error) report(data.error);
      else if (data.model && Math.abs(data.model.dims[0] - 64) < 0.1)
        cad.postMessage({ id: 2, doc, ext: "step" });
      else
        report(
          data.bytes?.length > 500
            ? "OK OpenCascade et STEP"
            : "Solide incorrect",
        );
    };
    cad.postMessage({ id: 1, doc });
  }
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
