<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# Brought in: find-the-space

- From: `/c/Users/perce/Documents/FindTheSpace/src/game.html` (file, named game.html), 2026-12-02
- Baseline: the tag `baseline/find-the-space`, holding only the game's files as they came in
- The original was not changed. Its history, if it had one, stays with it.

| File | Bytes | SHA-256 |
|---|---|---|
| `index.html` | 339292 | `a68b960dde447fcdda6b9ce45c4308ba918b08d2ff1c8806472f54cf0f2e5413` |

Added beside it in the same commit, so the page finds them (it loads `three.min.js` and
`three-post.js` next to itself), copied from the project's `assets/`:

| File | Bytes | SHA-256 |
|---|---|---|
| `three.min.js` | 603451 | `7ae04663bb431808bc025280122162029ea3a354efc5fcca8bd8f95d1a1933e9` |
| `three-post.js` | 24784 | `7efef311a689705cf04356addb4ea9582bda4d577997757f05e7dc9ec749c874` |

## Screenshots

| Shot | Result |
|---|---|
| `evidence/baseline/first.png` | drawn, 0 errors: setup screen (name, team, kit, look, language) over the 3D stadium |
| `evidence/baseline/start.png` | drawn, 0 errors: same screen (the `+ Nieuwe speler` click found no such button: a fresh device opens straight on the form) |
| `play-10s`, `play-30s` | NOT ASSESSED: the runner gave no reason; play needs a typed name and three choice screens, which the input log could not get through |

## Read from the game

Read with `game-read.sh` and by range in `index.html`. Line numbers are the file's.

**Read:** 794–833 (kits, cups), 1001–1032 (levels, themes), 2350–2639 (setup flow, match
flow, judging, coach-mode entry), 2781–2840 (daily challenge, play limit, live match start),
2958–2971 (live match shot), 3214–3243 (result screen, progress), 3483–3552 (input, loop start).

**Where each `[x]` lives:**

| Feature | Code | Screenshot |
|---|---|---|
| Several players, saved on the device | 2351–2382, 2500–2530 | first.png (form) |
| Flemish and French, read aloud | 1059 (`speak`), 2483–2490 (`setLang`) | first.png (language switch) |
| 5, 8 and 11 a side, position picker | 573 (`FORMATS`), 2427–2454 | — |
| 4 levels | 1001–1008 (`LEVELS`), 2564–2626 | — |
| Themes and daily challenge | 1010–1029 (`THEMES`), 2782–2789 (`DAILY`) | — |
| Cups, kits, stars, rating, share | 794–833, 3214–3238 | first.png (kits locked at 2, 4, 7, 10, 15 cups) |
| Coach mode, parents' area, daily limit | 2627–2639, 2790–2793, 3508–3521 | — |

**Not read:** 1–564 (page markup and CSS, skimmed by search only), 565–793 (formations,
`ROLE_INFO`, situation data `SITS`), 834–1000, 1033–2349 (helpers, sound, camera, 3D stadium,
look, animation and motion, tweens, scene state, drawing), 2640–2780 (coach editor and share
links), 2841–2957 and 2972–3213 (live match flow), 3244–3482 (progress details, cabinet,
stats), 3553–end (frame loop). `three.min.js` is minified and was not read. The `keydown`
listener the scan found (`Space Tab Enter x l`) was not located or read. Why anything is as
it is: INTENT UNKNOWN. How it feels: not read from code.

**Network:** `https://fonts.googleapis.com` (fonts Andika and Barlow Condensed). Not copied;
offline, the page falls back to system fonts.

**Worth knowing:** the parents' area code is hardcoded as `STATS_CODE='0000'` (line 3508).

**Tuning values found** (`game-read.sh` lines are the inline script's):

| Name | Value | Where |
|---|---|---|
| `LIVE_N` | 30 | `index.html:1009` |
| `ACTIONS` | 8 | `index.html:1031` |
| `PLAYER_H` | 17 | inline script 607 |
| `JUGGLE_MS` | 860 | inline script 1388 |
| `RUN_SPEED` | 38 | inline script 1541 |
| `FLOW_SETTLE` | 650 | `index.html:2820` |

Also per level, the decision time in seconds (`LEVELS[].time`, lines 1002–1007), and the star
thresholds 0.7 / 0.45 / 0.2 (line 3215).

**Counts:** `Math.random` 95 · `Date.now` 2 · `performance.now` 0 · `localStorage` 5 ·
`AudioContext` 1.
