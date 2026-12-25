import { useEffect, useRef, useState, lazy, Suspense } from "react";
const CAD = lazy(() => import("./cad"));
const PrintView = lazy(() =>
  import("./cad-scene").then((m) => ({ default: m.PrintView })),
);
import { Directory, Filesystem } from "@capacitor/filesystem";
import { Share } from "@capacitor/share";
import { Thumb } from "./scene";
import { addPart, palette, type Toy } from "./model";
import { useDB, put, update, native, parse, type Entry } from "./store";
import type { make } from "./engine";
export function Lock({ enter }: { enter: () => void }) {
  const timer = useRef(0),
    [waiting, wait] = useState(false);
  function cancel() {
    clearTimeout(timer.current);
    wait(false);
  }
  return (
    <button
      aria-label="Parents"
      style={{ touchAction: "none" }}
      onContextMenu={(e) => e.preventDefault()}
      onPointerDown={() => {
        wait(true);
        timer.current = window.setTimeout(() => {
          cancel();
          enter();
        }, 3000);
      }}
      onPointerCancel={cancel}
      onPointerLeave={cancel}
      onPointerUp={cancel}
    >
      {waiting ? "⏳" : "🔒"}
    </button>
  );
}
async function share(name: string, bytes: Uint8Array) {
  if (native) {
    let data = "";
    for (let i = 0; i < bytes.length; i += 16384)
      data += String.fromCharCode(...bytes.subarray(i, i + 16384));
    const { uri } = await Filesystem.writeFile({
      path: name,
      data: btoa(data),
      directory: Directory.Documents,
    });
    await Share.share({ title: name, files: [uri] });
  } else {
    const a = document.createElement("a");
    a.download = name;
    a.href = URL.createObjectURL(new Blob([new Uint8Array(bytes)]));
    a.click();
    setTimeout(() => URL.revokeObjectURL(a.href), 30000);
  }
}
type Report = ReturnType<typeof make>;
function ReportCard({ entry }: { entry: Entry }) {
  const t = entry.toy;
  const designs = useDB((d) => d.designs);
  const design = entry.addon && designs?.[entry.addon.index];
  const cut = entry.addon?.cut;
  const [result, set] = useState<Report>(),
    [error, fail] = useState(""),
    [msg, tell] = useState("");
  function change(v: Partial<Toy>) {
    put({ ...entry, toy: { ...t, ...v } });
  }
  useEffect(() => {
    set(undefined);
    fail("");
    const worker = design
      ? new Worker(new URL("./cad-worker.ts", import.meta.url), {
          type: "module",
        })
      : new Worker(new URL("./worker.ts", import.meta.url), {
          type: "module",
        });
    worker.onmessage = (e) => {
      if (e.data.error) fail(e.data.error);
      else set(e.data);
      worker.terminate();
    };
    worker.onerror = () => {
      fail("Moteur indisponible. Relancez l’application.");
      worker.terminate();
    };
    worker.postMessage(design ? { id: 1, doc: design, toy: t, cut } : t);
    return () => worker.terminate();
  }, [t, design, cut]);
  function repair() {
    put({ ...entry, id: crypto.randomUUID(), state: "atelier" });
    change({
      parts: t.parts.map((p, i) => ({
        ...p,
        hole: false,
        brush: [],
        r: 0,
        s: [1, 1, 1],
        b: i === 0 ? 0 : addPart(p.k).b,
        a: i === 0 ? 0 : addPart(p.k).a,
      })),
    });
    tell(
      "Formes rééquilibrées, trous comblés et pinceau lissé. Original conservé dans la galerie.",
    );
  }
  const send = (ext: string, data: Uint8Array) =>
    share("Mini-" + entry.id.slice(0, 8) + "." + ext, data).catch(() =>
      tell("Partage interrompu. Vérifiez le dossier Documents."),
    );
  return (
    <article>
      {result?.preview ? (
        <Suspense fallback={<p>Préparation…</p>}>
          <PrintView parts={result.preview} />
        </Suspense>
      ) : (
        <Thumb toy={t} />
      )}
      <p>
        {t.name} · {entry.state}
      </p>
      <button
        className="text"
        onClick={() =>
          put({
            ...entry,
            state: entry.state === "imprimée" ? "à imprimer" : "imprimée",
          })
        }
      >
        {entry.state === "imprimée"
          ? "Remettre à imprimer"
          : "Marquer imprimée"}
      </button>
      <div>
        <label>
          Hauteur en mm
          <input
            type="number"
            min="40"
            max="150"
            defaultValue={t.height}
            onBlur={(e) => {
              const height = Math.max(
                40,
                Math.min(150, Math.round(Number(e.target.value))),
              );
              e.target.value = String(height);
              change({ height });
            }}
          />
        </label>
      </div>
      {!!designs?.length && (
        <div className="addon">
          <label>
            Projet CAO
            <select
              value={entry.addon?.index ?? -1}
              onChange={(e) => {
                const index = Number(e.target.value);
                put({
                  ...entry,
                  state: "à imprimer",
                  addon: index < 0 ? undefined : { index, cut: !!cut },
                });
              }}
            >
              <option value="-1">Aucun</option>
              {designs.map((d, i) => (
                <option key={i} value={i}>
                  {d.name}
                </option>
              ))}
            </select>
          </label>
          {design && (
            <>
              <select
                aria-label="Combiner avec le jouet"
                value={cut ? "cut" : "add"}
                onChange={(e) =>
                  put({
                    ...entry,
                    state: "à imprimer",
                    addon: {
                      index: entry.addon!.index,
                      cut: e.target.value === "cut",
                    },
                  })
                }
              >
                <option value="add">Fusionner</option>
                <option value="cut">Creuser</option>
              </select>
              <p>
                Origine au centre du socle, Z vertical. Réglez la position dans
                le projet lié. La hauteur du jouet est réglée avant combinaison.
                Vérifiez le résultat et la solidité des attaches.
              </p>
            </>
          )}
        </div>
      )}
      {error ? (
        <p role="alert">{error}</p>
      ) : !result ? (
        <p>Vérification en cours…</p>
      ) : (
        <>
          <p>
            {result.dims.map((v) => v.toFixed(1)).join(" × ")} mm ·{" "}
            {(result.volume / 1000).toFixed(1)} cm³ · {result.colors.length}{" "}
            couleurs
          </p>
          <p>
            {design
              ? "Un solide fermé après combinaison. Les épaisseurs locales restent à vérifier."
              : "Un seul solide fermé, socle plat."}{" "}
            {!design &&
              Number.isFinite(result.minJoint) &&
              "Pénétration mesurée au minimum " +
                result.minJoint.toFixed(2) +
                " mm."}{" "}
            {result.support > 0
              ? "Surplombs au-delà de 50°. Prévoyez des supports."
              : "Aucun surplomb critique repéré."}{" "}
            Vérifiez les zones fines dans le trancheur.
          </p>
          {result.colors.map((c) => (
            <label key={c}>
              <b style={{ color: palette[c], background: "#eee" }}>●</b>{" "}
              Filament
              <input
                type="number"
                min="1"
                max="99"
                defaultValue={t.slots[c]}
                onBlur={(e) => {
                  const slots = t.slots.slice();
                  slots[c] = Math.max(
                    1,
                    Math.min(99, Math.round(Number(e.target.value))),
                  );
                  e.target.value = String(slots[c]);
                  change({ slots });
                }}
              />
            </label>
          ))}
          <div className="wrap">
            <button
              className="text mint"
              onClick={() => send("3mf", result.mf)}
            >
              3MF multicolore
            </button>
            <button className="text" onClick={() => send("stl", result.stl)}>
              STL monochrome
            </button>
          </div>
        </>
      )}
      <button className="text" onClick={repair}>
        Réparer automatiquement
      </button>
      <p>{msg}</p>
    </article>
  );
}
export function Parent({ home }: { home: () => void }) {
  const [a] = useState(() => Math.floor(Math.random() * 7) + 3),
    [b] = useState(() => Math.floor(Math.random() * 6) + 4),
    [ok, allow] = useState(false);
  const db = useDB(),
    [msg, tell] = useState(""),
    [id, pick] = useState("");
  const entries = db.items.filter((x) => x.state !== "atelier"),
    entry = entries.find((x) => x.id === id) ?? entries[0];
  const file = useRef<HTMLInputElement>(null);
  const [cad, studio] = useState(false);
  if (ok && cad)
    return (
      <Suspense fallback={<main>Chargement de l’atelier…</main>}>
        <CAD close={() => studio(false)} share={share} />
      </Suspense>
    );
  return (
    <main>
      <button aria-label="Accueil" onClick={home}>
        🏠
      </button>
      {!ok ? (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (Number(new FormData(e.currentTarget).get("answer")) === a * b)
              allow(true);
            else home();
          }}
        >
          <label>
            {a} × {b}
            <input autoFocus name="answer" inputMode="numeric" />
          </label>
          <button>✓</button>
        </form>
      ) : (
        <>
          <h2>Atelier de papa</h2>
          <button className="text mint" onClick={() => studio(true)}>
            Conception 3D avancée
          </button>
          {localStorage.fileError === "yes" && (
            <p>Écriture dans Documents interrompue. Faites une sauvegarde.</p>
          )}
          <div className="wrap">
            <button
              className="text"
              onClick={() =>
                share(
                  "Mini-sauvegarde.json",
                  new TextEncoder().encode(JSON.stringify(db)),
                ).catch(() => tell("Partage interrompu"))
              }
            >
              Sauvegarder
            </button>
            <button className="text" onClick={() => file.current?.click()}>
              Restaurer
            </button>
            <input
              hidden
              ref={file}
              type="file"
              accept=".json,application/json"
              onChange={async (e) => {
                const f = e.target.files?.[0];
                if (!f) return;
                try {
                  const data = parse(await f.text());
                  if (confirm("Remplacer les galeries par la sauvegarde ?")) {
                    update(data);
                    tell("Galeries restaurées.");
                  }
                } catch {
                  tell("Sauvegarde illisible. Galeries inchangées.");
                }
              }}
            />
          </div>
          <p>{msg}</p>
          <div className="wrap">
            {entries.map((x) => (
              <button key={x.id} className="text" onClick={() => pick(x.id)}>
                <Thumb toy={x.toy} />
                {x.toy.name} · {x.state}
              </button>
            ))}
          </div>
          {entry ? (
            <ReportCard key={entry.id} entry={entry} />
          ) : (
            <p>Aucun jouet reçu.</p>
          )}
        </>
      )}
    </main>
  );
}
