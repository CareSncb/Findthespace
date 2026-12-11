# Étape 4 — Reconstruction (bilan)

Date : 2026-12-11. Statut : **terminée, à valider** avant l'étape 5 (tests sur appareil et optimisation).

## Ce qui a été fait

| Pièce | Fichier(s) | État |
|---|---|---|
| Terrain manga dans tous les modes (stade, deux buts, tribunes, joueurs cel-shadés, ballon) | `presentation/manga_pitch.gd`, `manga_stadium.gd`, `tactical_rules.gd` (`build_pitch`), `open_close_match.gd` | Dans le vrai jeu |
| Avatar de l'enfant (prénom, peau, coiffure, maillot du profil) dans son équipe, anneau jaune sous lui | `manga_pitch.gd`, `AvatarStats`, `TeamData.lineup` | Testé |
| Course réelle : le joueur contrôlé court quand il bouge (vitesse mesurée), pas de course sur un saut de position | `player_character.gd` (`track_motion`) | Testé |
| Placement des coéquipiers et adversaires selon la situation (presseur, marquages, partenaires) | `TacticalRules.arrange_players` | Testé |
| Réactions : contrôle, frappe, célébration, déception, demi-tour | `live_match.gd` | En place |
| Jauge d'Esprit remplie par les bonnes places, technique spéciale quand elle est pleine (16 techniques, cinématique, ralenti, effets, son, but compté) | `match_technique_stage.gd`, `live_match.gd` | Testé + captures |
| 6 adversaires nommés : les Comètes (équipe de l'enfant) et **5 rivaux qui se relaient** à chaque match : Orages, Volcans, Lynx, Marées, Faucons (11 joueurs chacun, surnoms, signatures) | `data/teams.json`, `GameCatalog.rivals()` | Testé |
| Nom du rival au tableau de score (« TOI 1 · LES LYNX 0 ») | `live_match.gd`, `localization.gd` | En place |
| Tenues : 6 maillots (Corail, Bleu, Violet, Émeraude par étoiles ; **Noir** 10 trophées, **Or** 15 trophées) ; le rival passe en tenue extérieure si les couleurs se ressemblent | `profile_setup.gd`, `team_data.gd`, `teams.json` | Testé |
| **Situations** : 73 situations du jeu web portées (137 au total), situations à droite = miroir de la gauche (corrige un bug : les ailiers droits recevaient des situations de gauche) | `data/situations.json`, `scenario_data.gd` | Testé |
| **Trophées** : les 29 coupes et 70 défis du jeu web (générales, 15 coupes de poste, difficiles, gestes, Légende) ; « Nouveau trophée » sur l'écran de résultat ; armoire à trophées avec la progression de chaque défi | `data/trophies.json`, `match/trophy_book.gd`, `session_data.gd`, `main.gd`, `progress_dashboard.gd` | Testé + captures |
| **Gestes** (passement, Cruyff, élastico, petit pont, roulette, coup du sombrero) joués dans le match comme dans le jeu web : avant un but, et après un ballon récupéré vite ; comptés pour les coupes de gestes | `live_match.gd`, `MatchTechniqueStage.pick_skill` | Testé + captures |
| **Interface manga** : fond à lignes de vitesse et trame, cases encrées à ombre dure, boutons inclinés, titres en police condensée grasse, transition d'écran rapide, bulle de dialogue pour les conseils, jauge d'Esprit encrée | `presentation/manga_ui.gd`, `shaders/canvas_ui_manga_backdrop.gdshader`, `themes/match_day.tres`, tous les écrans | Captures avant/après |
| Ombres nettes (style manga, moins coûteuses sur mobile) | `project.godot` | En place |

## Ce qui fonctionne réellement (vérifié)

- **89 tests unitaires passent** (33 de plus qu'à l'étape 3 : techniques en match, situations, tenues,
  trophées, gestes, interface, rivaux).
- **Test de fumée : 216 chargements OK** (12 écrans × 3 formats × 3 tailles d'iPhone × 2 langues).
- Matchs joués de bout en bout en 5, 8 et 11 contre 11, à plusieurs postes ; techniques déclenchées
  et but compté ; geste avant un but ; armoire à trophées alimentée par des matchs.
- Fluidité sur PC (RTX 4090 portable) : 53 à 58 images/s en 11 contre 11, probablement plafonné par
  la synchronisation verticale. **Pas encore mesuré sur iPhone** (étape 5).
- Captures conservées dans `production/qa/evidence/step4/` :
  `ui/` (11 écrans avant/après), `ui_live/` (HUD du match), `goal/` (but avec geste), `trophies/`,
  `rivals/` (Volcans, Lynx), `kit_blue/`, et les séquences de techniques par format.

## Problèmes rencontrés et résolus

- L'écran de conseils débordait sur 3 lignes → la bulle grandit vers le haut avec la jauge.
- Le flash d'impact durait trop longtemps au ralenti → il ignore désormais le ralenti.
- La caméra restait figée après une cinématique → mise à jour à chaque image.
- Un joueur proche masquait le tireur pendant une technique → les joueurs autour sont cachés le temps du geste.
- Un identifiant de poste inconnu laissait le terrain sans joueur contrôlé → repli sur le premier poste, comme l'affichage.
- Pendant le travail, un remplacement automatique a effacé un graphique de l'écran de progression ;
  il a été retrouvé dans l'historique Codex et restauré à l'identique (vérifié par le test de fumée).

## Ce qui reste

- **Étape 5** : mesure sur iPhone (objectif 60 i/s en 11 contre 11 sur iPhone 11), compilation iOS
  du projet Godot par la CI (le workflow actuel construit encore la version web avec Capacitor).
- Police : *mis à jour à l'étape 5* — deux polices libres (SIL OFL) sont maintenant livrées dans
  `assets/fonts/` : Barlow Condensed ExtraBold Italic (titres, boutons) et Andika (texte).
- Finitions connues de l'étape 3 : pieds qui glissent un peu en course, traînée du ballon en « boules ».
- Rien n'est commité : tout est dans le dossier de travail.
