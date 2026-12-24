import { useEffect, useState, type ReactNode } from "react";
import { Scene, limit } from "./scene";
import { palette, group, addPart, type Toy, type Part, type V } from "./model";
import { Haptics, ImpactStyle } from "@capacitor/haptics";
import { Capacitor } from "@capacitor/core";
import { TextToSpeech } from "@capacitor-community/text-to-speech";
const native = Capacitor.isNativePlatform();
const sound = new Audio("./pop.wav");
export function feedback() {
  if (localStorage.silent !== "yes") {
    sound.currentTime = 0;
    void sound.play().catch(() => {});
  }
  if (native) void Haptics.impact({ style: ImpactStyle.Light }).catch(() => {});
}
export function say(text: string) {
  if (native) {
    void TextToSpeech.stop()
      .then(() => TextToSpeech.speak({ text, lang: "fr-FR", rate: 0.92 }))
      .catch(() => {});
  } else if (window.speechSynthesis) {
    speechSynthesis.cancel();
    const v = new SpeechSynthesisUtterance(text);
    v.lang = "fr-FR";
    speechSynthesis.speak(v);
  }
}
export function B({
  label,
  children,
  run,
  active = false,
}: {
  label: string;
  children: ReactNode;
  run: () => void;
  active?: boolean;
}) {
  return (
    <button
      aria-label={label}
      title={label}
      className={active ? "active" : ""}
      onClick={() => {
        run();
        if (
          !["Écouter", "Accueil", "Suite", "Avant", "Retour", "Sons"].includes(
            label,
          )
        )
          say(label);
      }}
    >
      {children}
    </button>
  );
}
export const icons = [
  "🫘",
  "🙂",
  "👀",
  "👄",
  "👂",
  "🦄",
  "💪",
  "🦶",
  "🐒",
  "🪽",
  "🎩",
  "👑",
  "🦸",
  "🛞",
  "🟣",
];
const names = [
  "ventre",
  "tête",
  "yeux",
  "bouche",
  "oreilles",
  "cornes",
  "bras",
  "pieds",
  "queue",
  "ailes",
  "chapeau",
  "couronne",
  "cape",
  "roues",
  "boule",
];
const steps = [[0], [1], [2, 3], [6, 7], [4, 5, 8, 9, 10, 11, 12, 13], [15]];
const hints = [
  "Choisis un ventre. Touche la flèche pour continuer.",
  "Ajoute une tête.",
  "Choisis des yeux ou une bouche.",
  "Ajoute des bras et des pieds.",
  "Décore ton ami.",
  "Choisis une couleur et touche ton ami. Touche l’étoile quand tu as fini.",
];
export function Workshop({
  initial,
  free,
  save,
  home,
  give,
}: {
  initial: Toy;
  free: boolean;
  save: (t: Toy) => void;
  home: () => void;
  give: (t: Toy) => void;
}) {
  const [toy, set] = useState(initial),
    [id, pick] = useState(0),
    [past, back] = useState<Toy[]>([]),
    [future, next] = useState<Toy[]>([]);
  const [step, go] = useState(0),
    [cat, choose] = useState(0),
    [sym, pair] = useState(true),
    [paint, color] = useState(-1),
    [brush, tool] = useState(0),
    [spin, finish] = useState(false),
    [view, turn] = useState({ yaw: 0, zoom: 1 });
  const p = toy.parts[id];
  useEffect(() => {
    if (!spin && free) document.querySelector("aside")?.scrollTo(0, 0);
  }, [free, spin]);
  const hint = spin
    ? "Bravo ! Donne ton jouet à papa."
    : free
      ? "Touche une forme, puis déplace-la avec ton doigt."
      : hints[step];
  useEffect(() => say(hint), [hint]);
  function commit(t: Toy, merge = false) {
    if (!merge) back([...past.slice(-79), toy]);
    next([]);
    set(t);
    save(t);
  }
  function edit(i: number, change: Partial<Part>, merge = false) {
    commit(
      {
        ...toy,
        parts: toy.parts.map((a, j) => (j === i ? { ...a, ...change } : a)),
      },
      merge,
    );
  }
  function remove(i: number) {
    if (i > 0 || toy.parts.length === 1) {
      commit({ ...toy, parts: toy.parts.filter((_, j) => j !== i) });
      pick(-1);
    }
  }
  function select(c: number) {
    choose(c);
    color(-1);
    tool(0);
    requestAnimationFrame(() =>
      document
        .querySelector(".choices")
        ?.scrollIntoView({
          block: "nearest",
          inline: "start",
          behavior: "smooth",
        }),
    );
  }
  function move(i: number) {
    go(i);
    select(steps[i][0]);
    if (i === step) say(hints[i]);
  }
  function add(k: number) {
    const a = addPart(k, sym),
      g = group(a);
    const j = toy.parts.findIndex((b) => group(b) === g);
    if (free && j >= 0 && g >= 2) {
      a.a += toy.parts.filter((b) => group(b) === g).length * 0.65;
    }
    if (!toy.parts.length) {
      a.k = g === 14 ? k : k % 6;
      a.mirror = false;
      a.s = g === 14 ? [1.5, 1.5, 1.5] : a.s;
    }
    if (j >= 0 && (!free || g < 2)) {
      edit(j, { k: a.k, mirror: a.mirror });
      pick(j);
    } else {
      pick(toy.parts.length);
      commit({ ...toy, parts: [...toy.parts, a] });
    }
  }
  function scale(f: V) {
    edit(id, { s: p.s.map((x, i) => limit(x * f[i], 0.55, 1.55)) as V });
  }
  function history(undo: boolean) {
    const a = undo ? past : future,
      t = a.at(-1);
    if (!t) return;
    if (undo) {
      back(a.slice(0, -1));
      next([...future, toy]);
    } else {
      next(a.slice(0, -1));
      back([...past, toy]);
    }
    set(t);
    save(t);
    pick(0);
  }
  const categories = free
    ? [14, ...icons.keys()].slice(0, 15).concat(15)
    : steps[step];
  return (
    <main className="studio">
      <header>
        <B label="Accueil" run={home}>
          🏠
        </B>
        <B label="Écouter" run={() => say(hint)}>
          🔊
        </B>
        {!spin && (
          <>
            <button
              aria-label="Annuler"
              disabled={!past.length}
              onClick={() => history(true)}
            >
              ↶
            </button>
            <button
              aria-label="Rétablir"
              disabled={!future.length}
              onClick={() => history(false)}
            >
              ↷
            </button>
            <button
              className="sun"
              disabled={!toy.parts.length}
              aria-label="Terminer"
              onClick={() => {
                turn({ yaw: 0, zoom: 1 });
                finish(true);
              }}
            >
              ⭐
            </button>
          </>
        )}
      </header>
      <Scene
        {...{ toy, id, pick, edit, remove, view, turn, spin, brush, paint }}
      />
      {spin ? (
        <>
          <div className="confetti">
            {Array.from({ length: 44 }, (_, i) => (
              <i
                key={i}
                style={{
                  left: i * 2.35 + "%",
                  background: palette[i % 9],
                  animationDelay: -(i % 11) * 0.27 + "s",
                }}
              />
            ))}
          </div>
          <footer>
            <B label="Retour" run={() => finish(false)}>
              ↩
            </B>
            <button className="sun text" onClick={() => give(toy)}>
              🎁 Donner à papa
            </button>
          </footer>
        </>
      ) : (
        <>
          <aside className={free ? "free" : "guided"}>
            {!free && (
              <section>
                {steps.map(([g], i) => (
                  <B
                    key={i}
                    label={hints[i]}
                    active={i === step}
                    run={() => move(i)}
                  >
                    {icons[g] || "🎨"}
                  </B>
                ))}
              </section>
            )}
            {categories.length > 1 && (
              <section>
                {categories.map((g) => (
                  <B
                    key={g}
                    label={names[g] || "Peinture"}
                    active={cat === g}
                    run={() => {
                      select(g);
                    }}
                  >
                    {icons[g] || "🎨"}
                  </B>
                ))}
              </section>
            )}
            <section className="choices" key={cat}>
              {cat === 15
                ? palette.map((c, i) => (
                    <B
                      key={c}
                      label={
                        "Peindre " +
                        [
                          "turquoise",
                          "orange",
                          "noir",
                          "blanc",
                          "jaune",
                          "violet",
                          "rose",
                          "bleu",
                          "vert",
                        ][i]
                      }
                      active={paint === i}
                      run={() => {
                        tool(0);
                        color(paint === i ? -1 : i);
                      }}
                    >
                      <i style={{ background: c }} />
                    </B>
                  ))
                : Array.from({ length: 6 }, (_, i) => (
                    <B
                      key={i}
                      label={
                        names[cat] +
                        " " +
                        ["rond", "large", "long", "carré", "poire", "goutte"][i]
                      }
                      run={() => add(cat * 6 + i)}
                    >
                      <svg viewBox="-20 -20 40 40">
                        <path
                          fill={palette[addPart(cat * 6).c]}
                          d={
                            [
                              "M-15 0a15 15 0 1 0 30 0a15 15 0 1 0 -30 0",
                              "M-18 0a18 12 0 1 0 36 0a18 12 0 1 0 -36 0",
                              "M-11 0a11 18 0 1 0 22 0a11 18 0 1 0 -22 0",
                              "M-9 -14H9Q15 -14 15 -8V8Q15 14 9 14H-9Q-15 14 -15 8V-8Q-15 -14 -9 -14",
                              "M0 -16C12 -16 26 16 0 16S-12 -16 0 -16",
                              "M0 16C12 16 26 -16 0 -16S-12 16 0 16",
                            ][i]
                          }
                        />
                        <ellipse
                          cx="-5"
                          cy="-6"
                          rx="4"
                          ry="3"
                          fill="#ffffff70"
                        />
                      </svg>
                    </B>
                  ))}
            </section>
            {!free && (
              <div className="arrows">
                {step > 0 && (
                  <B label="Avant" run={() => move(step - 1)}>
                    ←
                  </B>
                )}
                {step < 5 && (
                  <B label="Suite" run={() => move(step + 1)}>
                    ➜
                  </B>
                )}
              </div>
            )}
          </aside>
          <nav>
            <section>
              <B
                label="Paire"
                active={
                  p && [2, 4, 5, 6, 7, 9, 13].includes(group(p))
                    ? p.mirror
                    : sym
                }
                run={() => {
                  if (p && [2, 4, 5, 6, 7, 9, 13].includes(group(p))) {
                    pair(!p.mirror);
                    edit(id, { mirror: !p.mirror });
                  } else pair(!sym);
                }}
              >
                🦋
              </B>
              <button
                data-bin
                aria-label="Poubelle"
                disabled={!p || (id === 0 && toy.parts.length > 1)}
                onClick={() => remove(id)}
              >
                🗑️
              </button>
              <B
                label="Tourner la vue"
                run={() => turn({ ...view, yaw: view.yaw + 0.55 })}
              >
                🌐
              </B>
              <B
                label="Approcher"
                run={() =>
                  turn({ ...view, zoom: limit(view.zoom * 1.2, 0.55, 2) })
                }
              >
                🔍
              </B>
              <B
                label="Reculer"
                run={() =>
                  turn({ ...view, zoom: limit(view.zoom / 1.2, 0.55, 2) })
                }
              >
                🔭
              </B>
            </section>
            {p && (
              <section>
                <B label="Grandir" run={() => scale([1.12, 1.12, 1.12])}>
                  ＋
                </B>
                <B label="Réduire" run={() => scale([0.9, 0.9, 0.9])}>
                  −
                </B>
                <B label="Pivoter" run={() => edit(id, { r: p.r + 0.28 })}>
                  🔄
                </B>
                {id > 0 &&
                  ["←", "→", "↑", "↓"].map((x, i) => (
                    <B
                      key={x}
                      label={x}
                      run={() =>
                        edit(
                          id,
                          i < 2
                            ? { a: p.a + (i ? 1 : -1) * 0.18 }
                            : {
                                b: limit(
                                  p.b + (i === 2 ? 1 : -1) * 0.18,
                                  -1.57,
                                  1.57,
                                ),
                              },
                        )
                      }
                    >
                      {x}
                    </B>
                  ))}
              </section>
            )}
            {free && p && (
              <section>
                <B label="Étirer" run={() => scale([1, 1, 1.18])}>
                  ↕️
                </B>
                <B label="Gonfler" run={() => scale([1.13, 1.13, 1])}>
                  🎈
                </B>
                <B label="Aplatir" run={() => scale([1.12, 1, 0.8])}>
                  🥞
                </B>
                <B
                  label="Copier"
                  run={() => {
                    pick(toy.parts.length);
                    commit({
                      ...toy,
                      parts: [
                        ...toy.parts,
                        {
                          ...p,
                          k: id ? p.k : 84 + (p.k % 6),
                          a: p.a + 0.66,
                          b: Math.min(p.b, 1.05),
                          mirror: false,
                        },
                      ],
                    });
                  }}
                >
                  👯
                </B>
                <B
                  label="Trouer"
                  active={!!p.hole}
                  run={() => {
                    edit(id, { hole: !p.hole });
                    say(p.hole ? "Je rebouche" : "Un trou au milieu");
                  }}
                >
                  🍩
                </B>
                {[-1, 1].map((n) => (
                  <B
                    key={n}
                    label={n < 0 ? "Pousser" : "Tirer"}
                    active={brush === n}
                    run={() => {
                      color(-1);
                      tool(brush === n ? 0 : n);
                      say("Touche la pâte avec ton pinceau");
                    }}
                  >
                    {n < 0 ? "👇" : "☝️"}
                  </B>
                ))}
              </section>
            )}
            <section>
              <input
                aria-label="Lettres du socle"
                placeholder="ABC"
                maxLength={8}
                value={toy.name}
                onChange={(e) =>
                  commit({
                    ...toy,
                    name: e.target.value
                      .toUpperCase()
                      .normalize("NFD")
                      .replace(/[^A-Z ]/g, ""),
                  })
                }
              />
            </section>
          </nav>
        </>
      )}
    </main>
  );
}
