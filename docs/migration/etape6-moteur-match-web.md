# Étape 6 — Le moteur de match de la version web, porté dans Godot

Retour iPhone : « les situations en match et la simulation ne fonctionnent
toujours pas correctement… dans la version sans Godot tout fonctionnait ».
Le match Godot avait sa propre logique simplifiée. Il suit maintenant celle de
`src/game.html`, fonction par fonction.

## Ce qui vient du web

| Web (`src/game.html`) | Godot |
|---|---|
| `SITS`, `ALTS`, `D.*` (137 moments, conseils par mauvaise place) | `src/godot/data/situations.json`, régénéré par `tools/port/web_situations.mjs` |
| `CONFIG` (rayons, temps, vitesse de course…) | `situations.json` → `tuning`, lu par `WebRules.tune()` |
| `shape`, `compose` (miroir, petit décalage, place 11 contre 11, porteur, presseur, couloirs de passe dégagés, places « aussi bon » validées) | `WebRules.shape`, `WebRules.compose` |
| `judge` (bon / presque / faux / trop tard, conseil de la mauvaise place la plus proche) | `WebRules.judge`, via `TacticalRules.evaluate_position` |
| `pickLive` | `WebRules.pick_live` |
| `runLive`, `flowPhase`, `flowResolve`, `teamShift`, `flowShot`, `flowPassTo`, `flowMateLoses`, `flowIntercept`, `flowWin`, `flowSave`, `flowConceded`, `kick`, `runTo`, `kickoffReset` | `live_match.gd` : `_run_live`, `_flow_phase`, `_flow_resolve`, `_team_shift`, `_flow_shot`, `_pass_to`, `_mate_loses`, `_intercept`, `_win_ball`, `_save_ball`, `_conceded`, `_kick`, `_run_to`, `_kickoff_reset` |

Les identifiants des moments déjà enregistrés dans les profils (erreurs, points
faibles) sont conservés : le script de port les reprend.

## Corrections au passage

- **Terrain** : les coordonnées du terrain (100 × 140) tombent maintenant sur
  les lignes peintes du stade. Avant, les buts 3D étaient environ 15 unités
  derrière la ligne de but du jeu, donc les situations près d'un but étaient
  faussées (gardien, corners, tirs).
- Les 40 moments « thème » écrits à la main dans `scenario_data.gd` venaient du
  web : ils sont lus depuis le fichier de données, avec leurs identifiants.
- « Choisis ta place », « Vrai match » et « Thème » donnent le conseil propre à
  la mauvaise place choisie, comme le web.
- Seul écart volontaire : la séparation des joueurs fait 16 passes au lieu de 10,
  pour mieux dégager les couloirs de passe quand les joueurs sont serrés.

## Vérification

- `tests/unit/match/test_web_rules.gd` : 8 tests sur tous les moments, formats et
  postes (porteur sur la balle, départ loin de la bonne place, place idéale
  jugée bonne, conseils, couloirs, rayons, `pick_live`, 5 contre 5 seulement).
  Ensemble : 111 tests réussis.
- `tools/dev/check_live_flow.tscn` joue un match en direct entier avec des
  réponses bonnes, fausses, presque bonnes et absentes. Passé en 5 (attaquant),
  8 (gardien, milieu) et 11 (défenseur central, ailier droit) : 30 phases, la
  balle change d'équipe de 12 à 22 fois, buts des deux côtés, porteur toujours
  de la bonne équipe avec la balle aux pieds. Repassé avec la jauge d'esprit
  toujours pleine (techniques spéciales).
- Smoke : 216 chargements. Parcours menu + quitter : 13/13.
- Captures : `production/qa/evidence/live-web/`.
- Une fois, en fenêtre, le moteur a écrit « The axis … must be normalized » ;
  ce n'est pas revenu dans les parties suivantes, rien de visible à l'écran.
