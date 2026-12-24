import { probe } from "./probe";
import { Lock, Parent } from "./parent";
import { createRoot } from "react-dom/client";
import { useEffect, useState } from "react";
import { B, say, feedback, Workshop } from "./workshop";
import { Thumb } from "./scene";
import { palette, preset, type Toy } from "./model";
import { boot, useDB, update, put, type Entry } from "./store";
import "./style.css";
const avatars = ["🐯", "🐰", "🐳", "🦊", "🐸", "🦉"];
function App() {
  const { owner, items } = useDB();
  const [page, show] = useState("home"),
    [free, mode] = useState(false),
    [id, set] = useState(""),
    [quiet, mute] = useState(localStorage.silent === "yes");
  const entry = items.find((e) => e.id === id);
  const home = () => show("home");
  const hint =
    page === "home"
      ? "Choisis le poussin pour jouer avec moi, ou la fusée pour créer tout seul."
      : page === "start"
        ? "Choisis un ami ou touche le dé pour une surprise."
        : page === "gallery"
          ? "Voici tes jouets. Touche un ami pour jouer."
          : "Choisis ton animal.";
  useEffect(() => {
    if (["home", "start", "gallery", "profiles"].includes(page)) say(hint);
  }, [page, hint]);
  function open(e: Entry) {
    set(e.id);
    show("studio");
  }
  function create(toy: Toy, f = free) {
    const e: Entry = {
      id: crypto.randomUUID(),
      owner,
      toy,
      free: f,
      state: "atelier",
    };
    put(e);
    open(e);
  }
  if (page === "parent") return <Parent home={home} />;
  if (page === "studio" && entry)
    return (
      <Workshop
        initial={entry.toy}
        free={entry.free}
        home={home}
        save={(toy) => put({ ...entry, toy, state: "atelier" })}
        give={(toy) => {
          put({ ...entry, toy, state: "à imprimer" });
          say("Ton jouet est prêt pour papa !");
          show("gallery");
        }}
      />
    );
  return (
    <main>
      <header>
        {page === "home" ? (
          <button
            aria-label="Mon avatar"
            style={{ background: palette[owner] }}
            onClick={() => show("profiles")}
          >
            {avatars[owner]}
          </button>
        ) : (
          <B label="Accueil" run={home}>
            🏠
          </B>
        )}
        <B label="Écouter" run={() => say(hint)}>
          🔊
        </B>
        <B
          label="Sons"
          run={() => {
            localStorage.silent = quiet ? "no" : "yes";
            mute(!quiet);
          }}
        >
          {quiet ? "🔕" : "🔔"}
        </B>
        <Lock enter={() => show("parent")} />
      </header>
      {page === "home" && (
        <>
          <h1>
            Mini <em>Sculpteurs</em>
          </h1>
          <div className="hero">
            <Thumb toy={preset(0)} />
            <Thumb toy={preset(1)} />
            <Thumb toy={preset(4)} />
          </div>
          <div className="wrap">
            {["Je m’amuse", "Je crée"].map((x, i) => (
              <button
                className="tile"
                key={x}
                onClick={() => {
                  mode(!!i);
                  show("start");
                }}
              >
                {i ? "🚀" : "🐣"}
                <span>{x}</span>
              </button>
            ))}
          </div>
          <button className="text" onClick={() => show("gallery")}>
            🖼️ Mes jouets
          </button>
        </>
      )}
      {page === "profiles" && (
        <div className="wrap">
          {avatars.map((x, i) => (
            <button
              className="tile"
              key={x}
              style={{ background: palette[i] }}
              onClick={() => {
                update({ owner: i });
                home();
              }}
            >
              {x}
            </button>
          ))}
        </div>
      )}
      {page === "start" && (
        <div className="wrap">
          {["🐱", "👾", "🤖", "🦕", "👸", "🚗", "📄", "🎲"].map((x, i) => (
            <button
              key={x}
              className="tile"
              onClick={() => {
                const t = preset(i === 7 ? Math.floor(Math.random() * 6) : i);
                if (i === 7)
                  t.parts.forEach((p) => (p.c = Math.floor(Math.random() * 9)));
                create(t);
              }}
            >
              {x}
            </button>
          ))}
        </div>
      )}
      {page === "gallery" && (
        <div className="wrap">
          <B label="Nouveau" run={() => show("start")}>
            ＋
          </B>
          {items
            .filter((e) => e.owner === owner)
            .map((e) => (
              <article key={e.id}>
                <button
                  aria-label="Ouvrir"
                  className="tile"
                  onClick={() => open(e)}
                >
                  <Thumb toy={e.toy} />
                </button>
                <B label="Dupliquer" run={() => create(e.toy, e.free)}>
                  👯
                </B>
                {e.state !== "atelier" && "🎁"}
              </article>
            ))}
        </div>
      )}
    </main>
  );
}
document.addEventListener("click", (e) => {
  if ((e.target as Element).closest("button")) feedback();
});
void boot().then(() => {
  createRoot(document.getElementById("root")!).render(<App />);
  probe();
});
