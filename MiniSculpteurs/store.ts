import { create } from "zustand";
import { validateDesign, type Design } from "./cad-model";
import { Filesystem, Directory, Encoding } from "@capacitor/filesystem";
import { Capacitor } from "@capacitor/core";
import { App } from "@capacitor/app";
import { start, type Toy } from "./model";
export type Entry = {
  id: string;
  owner: number;
  toy: Toy;
  addon?: { index: number; cut: boolean };
  free: boolean;
  state: "atelier" | "à imprimer" | "imprimée";
};
type Data = {
  version: 2;
  owner: number;
  items: Entry[];
  time: number;
  designs?: Design[];
};
export const native = Capacitor.isNativePlatform();
const path = "MiniSculpteurs.json",
  directory = Directory.Documents,
  encoding = Encoding.UTF8;
export function parse(raw: string): Data {
  const d = JSON.parse(raw);
  if (d.version === 1) {
    d.version = 2;
    for (const e of d.items) e.toy = { ...start(), ...e.toy };
  }
  if (
    d.version !== 2 ||
    !Array.isArray(d.items) ||
    !Number.isInteger(d.owner) ||
    d.owner < 0 ||
    d.owner > 5
  )
    throw Error("Sauvegarde inconnue");
  for (const e of d.items as Entry[]) {
    const t = e.toy;
    if (
      !t ||
      !Array.isArray(t.parts) ||
      !Array.isArray(t.slots) ||
      t.slots.length !== 9 ||
      !t.slots.every((x) => Number.isInteger(x) && x >= 1 && x <= 99) ||
      !Number.isFinite(t.height) ||
      t.height < 40 ||
      t.height > 150 ||
      !/^[A-Z ]{0,8}$/.test(t.name) ||
      typeof e.id !== "string"
    )
      throw Error("Création invalide");
    for (const p of t.parts)
      if (
        !Number.isInteger(p.k) ||
        p.k < 0 ||
        p.k >= 90 ||
        !Number.isInteger(p.c) ||
        p.c < 0 ||
        p.c > 8 ||
        p.s.length !== 3 ||
        !p.s.every((x) => x >= 0.55 && x <= 1.55) ||
        ![p.a, p.b, p.r].every(Number.isFinite)
      )
        throw Error("Pièce invalide");
  }
  d.designs ??= [];
  if (!Array.isArray(d.designs)) throw Error("Projets illisibles");
  d.designs.forEach(validateDesign);
  return d;
}
const empty: Data = { version: 2, owner: 0, time: 0, items: [] };
export const useDB = create<Data>(() => empty);
let chain = Promise.resolve();
export function persist() {
  const data = JSON.stringify(useDB.getState());
  localStorage.setItem(path, data);
  if (native)
    chain = chain
      .then(async () => {
        await Filesystem.writeFile({ path, directory, data, encoding });
      })
      .catch(() => {
        localStorage.fileError = "yes";
      });
}
export function update(change: Partial<Data>) {
  useDB.setState({ ...change, time: Date.now() });
  persist();
}
export function put(entry: Entry) {
  update({
    items: [entry, ...useDB.getState().items.filter((e) => e.id !== entry.id)],
  });
}
export async function boot() {
  let current = empty;
  try {
    current = parse(localStorage.getItem(path) || "");
  } catch {
    /* première visite */
  }
  if (native) {
    try {
      const saved = parse(
        String((await Filesystem.readFile({ path, directory, encoding })).data),
      );
      if (saved.time > current.time) current = saved;
    } catch {
      /* reprise depuis le cache */
    }
    await App.addListener("appStateChange", ({ isActive }) => {
      if (!isActive) persist();
    });
  }
  useDB.setState(current);
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) persist();
  });
}
