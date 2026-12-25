import { useEffect, useRef, useState } from "react";
import { useDB, update } from "./store";
import {
  example,
  feature,
  labels,
  family,
  modes,
  creates,
  choices,
  validateDesign,
  type Kind,
  type Design,
  type Op,
} from "./cad-model";
import { Sketch, Viewport, type Preview, type Hit } from "./cad-scene";
import { palette } from "./model";
import "./cad.css";
type Props = {
  close: () => void;
  share: (file: string, data: Uint8Array) => Promise<void>;
};
const tools = Object.keys(family) as Kind[];
const tabs = ["Construire", "Historique", "Cotes", "Corps", "Exporter"];
const examples = [
  "Bride réglable",
  "Boîtier",
  "Turbine",
  "Vase torsadé",
  "Projet vide",
  "Socle à suspendre",
];
function message(e: unknown) {
  return e instanceof Error ? e.message : String(e);
}
export default function CAD(props: Props) {
  const list = useDB((d) => d.designs);
  const [idx, select] = useState(0),
    [msg, note] = useState("");
  const projects = list?.length ? list : [example()];
  function save(d: Design, i = idx) {
    const designs = projects.slice();
    designs[i] = d;
    if (JSON.stringify({ ...useDB.getState(), designs }).length > 3900000)
      throw Error(
        "Stockage local plein. Exportez le projet et libérez de la place.",
      );
    update({ designs });
  }
  function add(d: Design) {
    try {
      save(d, projects.length);
      select(projects.length);
      note("");
    } catch (e) {
      note(message(e));
    }
  }
  const file = useRef<HTMLInputElement>(null);
  return (
    <main className="cad">
      <div className="cadhead">
        <button onClick={props.close}>‹ Parent</button>
        <select
          aria-label="Projet actuel"
          value={idx}
          onChange={(e) => select(Number(e.target.value))}
        >
          {projects.map((d, i) => (
            <option value={i} key={i}>
              {d.name}
            </option>
          ))}
        </select>
        <select
          aria-label="Nouveau projet"
          value=""
          onChange={(e) => {
            const v = e.target.value;
            if (v === "import") file.current?.click();
            else
              add(
                v === "copy"
                  ? { ...projects[idx], name: projects[idx].name + " copie" }
                  : example(Number(v)),
              );
          }}
        >
          <option value="" disabled>
            ＋ Projet
          </option>
          {examples.map((s, i) => (
            <option key={i} value={i}>
              {s}
            </option>
          ))}
          <option value="copy">Dupliquer</option>
          <option value="import">Ouvrir un projet JSON</option>
        </select>
        <input
          type="file"
          hidden
          ref={file}
          accept=".json"
          onChange={async (e) => {
            const f = e.target.files?.[0];
            e.target.value = "";
            if (!f) return;
            try {
              add(validateDesign(JSON.parse(await f.text())));
            } catch {
              note("Projet incompatible");
            }
          }}
        />
        {msg && <span role="alert">{msg}</span>}
      </div>
      <Editor key={idx} {...props} doc={projects[idx]} save={save} />
    </main>
  );
}
function Editor({
  doc,
  save,
  share,
}: Props & { doc: Design; save: (d: Design) => void }) {
  const [hit, selectPoint] = useState<Hit>();
  const [past, undo] = useState<Design[]>([]),
    [future, redo] = useState<Design[]>([]);
  const [tab, go] = useState(0),
    [index, pick] = useState(0),
    [body, focus] = useState(0),
    [drawing, draw] = useState(false);
  const [model, display] = useState<Preview>(),
    [busy, wait] = useState(""),
    [error, fail] = useState(""),
    [msg, note] = useState(""),
    [cycle, reload] = useState(0);
  const worker = useRef<Worker | null>(null),
    serial = useRef(0),
    timer = useRef(0),
    calls = useRef(0),
    input = useRef<HTMLInputElement>(null);
  const { ops } = doc,
    op = ops[index],
    tints = doc.tints ?? [];
  const current = body < (model?.parts.length ?? 0) ? body : 0;
  function stop() {
    clearTimeout(timer.current);
    worker.current?.terminate();
    worker.current = null;
    serial.current++;
    calls.current = 0;
  }
  function request(ext?: string) {
    if (!worker.current)
      worker.current = new Worker(new URL("./cad-worker.ts", import.meta.url), {
        type: "module",
      });
    const w = worker.current,
      id = ++serial.current;
    wait(ext ? "Préparation du fichier…" : "Calcul du solide…");
    note("");
    clearTimeout(timer.current);
    function problem(m: string) {
      stop();
      wait("");
      fail(m);
    }
    timer.current = window.setTimeout(
      () =>
        problem(
          "Calcul trop long. Simplifiez les répétitions ou annulez la dernière opération.",
        ),
      60000,
    );
    w.onerror = (e) =>
      problem(e.message || "Moteur interrompu. Relancez le calcul.");
    w.onmessage = ({ data }) => {
      if (data.id !== serial.current) return;
      clearTimeout(timer.current);
      wait("");
      if (data.error) {
        if (ext) note(data.error);
        else fail(data.error);
        return;
      }
      if (data.bytes) {
        void send(data.ext, data.bytes);
        return;
      }
      if (data.analysis) {
        note(data.analysis);
        return;
      }
      fail("");
      selectPoint(undefined);
      display(data.model);
    };
    w.postMessage({ id, doc, ext });
  }
  useEffect(() => () => stop(), []);
  useEffect(() => {
    if (!ops.some((o) => !o.off)) {
      stop();
      display(undefined);
      fail("");
      wait("");
      return;
    }
    if (++calls.current > 12) stop();
    wait("Calcul…");
    fail("");
    const delay = setTimeout(() => request(), 180);
    return () => {
      clearTimeout(delay);
      serial.current++;
    };
  }, [ops, doc.params, cycle]);
  function change(d: Design) {
    try {
      save(d);
      note("");
      undo([...past.slice(-79), doc]);
      redo([]);
    } catch (e) {
      note(message(e));
    }
  }
  function history(prev: boolean) {
    const target = (prev ? past : future).at(-1);
    if (!target) return;
    save(target);
    undo(prev ? past.slice(0, -1) : [...past, doc]);
    redo(prev ? [...future, doc] : future.slice(0, -1));
    pick(Math.max(0, Math.min(index, target.ops.length - 1)));
    draw(false);
  }
  function patch(v: Partial<Op>) {
    change({
      ...doc,
      ops: ops.map((o, i) => (i === index ? { ...o, ...v } : o)),
    });
  }
  function field(k: string, v: string) {
    if (v !== op.fields[k]) patch({ fields: { ...op.fields, [k]: v } });
  }
  function append(o: Op) {
    if (ops.length >= 150) {
      note("150 opérations par projet");
      return;
    }
    change({ ...doc, ops: [...ops, o] });
    pick(ops.length);
    go(1);
    draw(false);
  }
  function reorder(delta: number) {
    const a = ops.slice();
    a.splice(index, 1);
    a.splice(index + delta, 0, op);
    pick(index + delta);
    change({ ...doc, ops: a });
  }
  async function send(ext: string, bytes: Uint8Array) {
    try {
      await share(
        (doc.name.replace(/[^\p{L}0-9_-]+/gu, "-") || "Piece") + "." + ext,
        bytes,
      );
    } catch {
      note("Partage interrompu");
    }
  }
  function tint(i: number) {
    const a = tints.slice();
    a[current] = i;
    change({ ...doc, tints: a });
  }
  const sketch = op && ["sketch", "revolve"].includes(op.kind);
  const floatFields = ["x", "y", "z", "rx", "ry", "rz"];
  const copies = ["repeat", "circle", "dx", "dy", "dz"];
  function controls(keys: string[]) {
    return (
      <div className="fields">
        {keys.map((k) => (
          <label key={k}>
            {labels[k] ?? k}
            {choices[k] ? (
              <select
                value={op.fields[k]}
                onChange={(e) => field(k, e.target.value)}
              >
                {choices[k].map((s, i) => (
                  <option value={i} key={i}>
                    {s}
                  </option>
                ))}
              </select>
            ) : (
              <input
                key={index + ":" + op.fields[k]}
                defaultValue={op.fields[k]}
                autoCapitalize="off"
                autoCorrect="off"
                onKeyDown={(e) => {
                  if (e.key === "Enter") e.currentTarget.blur();
                }}
                onBlur={(e) => field(k, e.target.value)}
              />
            )}
          </label>
        ))}
      </div>
    );
  }
  return (
    <>
      <div className="workspace">
        <div className="viewer">
          {drawing && sketch ? (
            <Sketch
              key={index}
              op={op}
              change={(points) => patch({ points })}
            />
          ) : model ? (
            <Viewport
              model={model}
              tints={tints}
              active={current}
              onPick={(h) => {
                focus(h.index);
                selectPoint(h);
              }}
            />
          ) : (
            <p>{busy ? "" : "Choisissez une forme pour commencer."}</p>
          )}
          {busy && (
            <div className="calc" role="status">
              {busy}
            </div>
          )}
          {error && (
            <div className="warning" role="alert">
              {error}
              {model && " · Dernier aperçu valide"}{" "}
              <button onClick={() => reload(cycle + 1)}>Recalculer</button>
            </div>
          )}
        </div>
        <div className="inspector">
          <div className="strip tabs">
            {tabs.map((s, i) => (
              <button
                key={s}
                onClick={() => {
                  go(i);
                  draw(false);
                }}
                aria-pressed={tab === i}
              >
                {s}
              </button>
            ))}
          </div>
          <div className="panel" key={tab}>
            {tab === 0 && (
              <>
                {[
                  "Volumes et esquisses",
                  "Profils et mécanique",
                  "Finitions",
                  "Transformations",
                ].map((name, i) => (
                  <div key={name}>
                    <h3>{name}</h3>
                    <div className="toolgrid">
                      {tools
                        .slice([0, 8, 17, 22][i], [8, 17, 22, 28][i])
                        .map((k) => (
                          <button
                            key={k}
                            disabled={
                              (!creates(k) || k === "hole") && !ops.length
                            }
                            onClick={() =>
                              k === "step"
                                ? input.current?.click()
                                : append(feature(k))
                            }
                          >
                            {family[k]}
                          </button>
                        ))}
                    </div>
                  </div>
                ))}
                <input
                  type="file"
                  hidden
                  ref={input}
                  accept=".step,.stp"
                  onChange={async (e) => {
                    const f = e.target.files?.[0];
                    e.target.value = "";
                    if (!f) return;
                    if (f.size > 2000000) {
                      note("Import limité à 2 Mo sur mobile");
                      return;
                    }
                    const a = new Uint8Array(await f.arrayBuffer());
                    let data = "";
                    for (let i = 0; i < a.length; i += 16000)
                      data += String.fromCharCode(...a.subarray(i, i + 16000));
                    append({ ...feature("step"), source: btoa(data) });
                  }}
                />
              </>
            )}
            {tab === 1 &&
              (op ? (
                <>
                  <h3>
                    {index + 1} · {family[op.kind]}
                  </h3>
                  {creates(op.kind) &&
                    (index > 0 || op.mode === 1 || op.mode === 2) && (
                      <label>
                        Opération
                        <select
                          value={op.mode}
                          onChange={(e) =>
                            patch({ mode: Number(e.target.value) })
                          }
                        >
                          {modes.map((s, i) => (
                            <option value={i} key={s}>
                              {s}
                            </option>
                          ))}
                        </select>
                      </label>
                    )}
                  {sketch && (
                    <>
                      <button onClick={() => draw(!drawing)}>
                        {drawing ? "Revoir en 3D" : "Modifier le profil"}
                      </button>
                      <p>
                        Touchez la grille pour ajouter un point. Glissez un
                        sommet pour le déplacer. En Bézier, un point sur deux
                        dirige la courbe.
                      </p>
                    </>
                  )}
                  {op.kind === "gear" && (
                    <p>
                      Dents trapézoïdales pour maquette, sans profil en
                      développante.
                    </p>
                  )}
                  {op.kind === "thread" && (
                    <p>Filet arrondi, sans norme de visserie.</p>
                  )}
                  {controls(
                    Object.keys(op.fields).filter(
                      (k) =>
                        !creates(op.kind) ||
                        (!floatFields.includes(k) && !copies.includes(k)),
                    ),
                  )}
                  {creates(op.kind) && (
                    <>
                      <details>
                        <summary>Position et rotation</summary>
                        {controls(floatFields)}
                      </details>
                      <details>
                        <summary>Répéter la forme</summary>
                        <p>
                          Un rayon non nul crée un cercle. Les pas décalent
                          chaque copie.
                        </p>
                        {controls(copies)}
                      </details>
                    </>
                  )}
                  <div className="toolgrid">
                    <button disabled={index === 0} onClick={() => reorder(-1)}>
                      Avancer
                    </button>
                    <button
                      disabled={index === ops.length - 1}
                      onClick={() => reorder(1)}
                    >
                      Reculer
                    </button>
                    <button onClick={() => patch({ off: !op.off })}>
                      {op.off ? "Réactiver" : "Suspendre"}
                    </button>
                    <button onClick={() => append({ ...op })}>Dupliquer</button>
                    <button
                      onClick={() => {
                        change({
                          ...doc,
                          ops: ops.filter((_, i) => i !== index),
                        });
                        pick(Math.max(0, index - 1));
                        draw(false);
                      }}
                    >
                      Retirer
                    </button>
                  </div>
                </>
              ) : (
                <p>Ajoutez une forme dans Construire.</p>
              ))}
            {tab === 2 && (
              <>
                <h3>Paramètres liés</h3>
                <label>
                  Nom du projet
                  <input
                    defaultValue={doc.name}
                    onBlur={(e) =>
                      change({ ...doc, name: e.target.value.trim() || "Pièce" })
                    }
                  />
                </label>
                <p>
                  Une formule par ligne, dans l’ordre de calcul. Utilisez
                  ensuite ces noms dans les dimensions en mm. Opérateurs + − × ÷
                  à saisir avec + - * /.
                </p>
                <textarea
                  aria-label="Formules"
                  key={doc.params}
                  autoCorrect="off"
                  autoCapitalize="off"
                  spellCheck={false}
                  defaultValue={doc.params}
                  onBlur={(e) => {
                    if (e.target.value !== doc.params)
                      change({ ...doc, params: e.target.value });
                  }}
                />
                <button
                  onClick={() => {
                    if (!busy) reload(cycle + 1);
                  }}
                >
                  Appliquer les cotes
                </button>
              </>
            )}
            {tab === 3 && model && (
              <>
                <h3>{model.parts.length} corps</h3>
                <p>
                  Touchez deux points du solide pour mesurer leur écart. La
                  masse est supposée uniforme.
                </p>
                <select
                  aria-label="Corps sélectionné"
                  value={current}
                  onChange={(e) => {
                    focus(Number(e.target.value));
                    selectPoint(undefined);
                  }}
                >
                  {model.parts.map((s, i) => (
                    <option key={i} value={i}>
                      Corps {i + 1} · {(s.volume / 1000).toFixed(2)} cm³
                    </option>
                  ))}
                </select>
                <p>
                  {model.parts[current].faces.length} faces · Couleur et
                  filament 3MF
                </p>
                <button
                  disabled={model.parts.length < 2 || !!busy || !!error}
                  onClick={() => request("analyse")}
                >
                  Analyser les interférences
                </button>
                <div className="toolgrid">
                  <button
                    onClick={() =>
                      append(feature("position", { part: current + 1 }))
                    }
                  >
                    Positionner ce corps
                  </button>
                  <button
                    disabled={model.parts.length < 2}
                    onClick={() =>
                      append(
                        feature("mate", {
                          part: current + 1,
                          ref: current === 0 ? 2 : 1,
                        }),
                      )
                    }
                  >
                    Aligner
                  </button>
                  <button
                    disabled={model.parts.length < 2}
                    onClick={() =>
                      append(
                        feature("combine", {
                          part: current + 1,
                          ref: current === 0 ? 2 : 1,
                        }),
                      )
                    }
                  >
                    Combiner
                  </button>
                  <button
                    disabled={!hit || !!busy || !!error}
                    onClick={() => {
                      if (hit) {
                        const [x, y, z] = hit.pt,
                          [nx, ny, nz] = hit.n;
                        append(feature("drill", { x, y, z, nx, ny, nz }));
                      }
                    }}
                  >
                    Percer au point
                  </button>
                </div>
                <div className="swatches">
                  {palette.map((c, i) => (
                    <button
                      key={i}
                      style={{ background: c }}
                      aria-pressed={(tints[current] ?? 0) === i}
                      onClick={() => tint(i)}
                    >
                      {i + 1}
                    </button>
                  ))}
                </div>
              </>
            )}
            {tab === 4 && (
              <>
                <h3>Fichiers de fabrication</h3>
                <p>
                  STEP conserve les surfaces et la position. STL et 3MF sont
                  centrés sur le plateau. Les corps séparés peuvent rester
                  indépendants. Vérifiez les appuis avant impression.
                </p>
                <div className="toolgrid">
                  {["step", "3mf", "stl", "svg"].map((ext) => (
                    <button
                      disabled={!!busy || !!error || !model}
                      key={ext}
                      onClick={() => request(ext)}
                    >
                      {ext === "svg" ? "Plan SVG" : ext.toUpperCase()}
                    </button>
                  ))}
                </div>
                <h3>Projet modifiable</h3>
                <button
                  onClick={() =>
                    send("json", new TextEncoder().encode(JSON.stringify(doc)))
                  }
                >
                  Projet JSON
                </button>
              </>
            )}
          </div>
        </div>
      </div>
      <div className="timeline">
        <button
          aria-label="Annuler CAO"
          disabled={!past.length}
          onClick={() => history(true)}
        >
          ↶
        </button>
        <button
          aria-label="Rétablir CAO"
          disabled={!future.length}
          onClick={() => history(false)}
        >
          ↷
        </button>
        <div className="strip">
          {ops.map((o, i) => (
            <button
              key={i}
              aria-pressed={i === index}
              className={o.off ? "muted" : ""}
              onClick={() => {
                go(1);
                pick(i);
                draw(false);
              }}
            >
              {i + 1} · {family[o.kind]}
            </button>
          ))}
        </div>
      </div>
      {msg && (
        <button className="notice" onClick={() => note("")}>
          {msg} ×
        </button>
      )}
    </>
  );
}
