# Étape 5 — Tests et optimisation (bilan)

Date : 2026-12-11. Statut : **fait sur PC ; reste la vérification sur iPhone**, qui demande la compilation iOS sur GitHub.

## Ce qui a été fait

| Pièce | Fichier(s) | État |
|---|---|---|
| Polices libres (SIL OFL) embarquées : Barlow Condensed ExtraBold Italic pour les titres et boutons (celle du jeu web), Andika pour le texte | `assets/fonts/` (avec les licences), `themes/match_day.tres`, `presentation/manga_ui.gd` | Captures `production/qa/evidence/step5/fonts/` |
| Outil de mesure du match (images/s, centiles, temps GPU/CPU du terrain, triangles, appels de dessin, mémoire, à-coups) | `tools/dev/perf_match.tscn` | Rapport `production/qa/perf-2026-12-11.md` |
| Niveaux de détail des joueurs rétablis : −80 % de triangles | `characters/kit_mesh.gd` | Mesuré, captures `step5/lod/` |
| Terrain 3D rendu à la définition réelle de l'écran (net sur iPhone), réglable | `presentation/manga_pitch.gd` (`create_view`), `tuning.json` | Mesuré |
| Textures inutiles des modèles réduites (−80 Mo de mémoire vidéo) | `assets/characters/quaternius/**/T_*.png.import` | Mesuré |
| À-coups supprimés : voix (liste des voix en cache, interruption seulement sur mobile), sons des techniques préparés en arrière-plan | `match_audio.gd` | Mesuré |
| **Contacts sans moteur physique** : les joueurs gardent un écart minimal (personne ne se superpose) ; le ballon passe par-dessus un joueur sur sa trajectoire au lieu de le traverser ; le joueur de l'enfant contourne les autres | `match/ball_path.gd`, `tactical_rules.gd`, `live_match.gd`, `scenario_data.gd` (`min_player_gap`), `tuning.json` | 7 tests unitaires |
| Paquet iOS allégé : outils, tests, docs, captures, prototypes et fichiers du jeu web exclus | `export_presets.cfg`, `.gdignore` dans `docs/`, `prototypes/`, `www/` | Paquet vérifié : 8,6 Mo |
| Correctifs : erreur « Lambda capture was freed » à chaque changement d'écran ; terrain sans joueur contrôlé avec un poste inconnu | `main.gd`, `manga_pitch.gd` | Test de fumée propre |

## Ce qui fonctionne réellement (vérifié)

- **96 tests unitaires passent** (7 de plus : contacts ballon et joueurs, dont « aucune superposition dans
  aucune situation » pour 5, 8 et 11 contre 11).
- **Test de fumée : 216 chargements OK**, sans aucune erreur dans le journal.
- Mesures dans `production/qa/perf-2026-12-11.md` : 11 contre 11 à ~2 ms par image sur PC, 245 000 triangles.

## Ce qui n'a pas pu être vérifié

- **Rien n'a tourné sur un iPhone.** La compilation iOS Godot de ton `ios.yml` (modification locale non
  commitée) n'a jamais été lancée : la branche `ios-app` sur GitHub contient encore l'ancienne compilation
  web/Capacitor. Elle ne se lance qu'après un commit et un push sur `ios-app`, ce qui **remplace l'IPA
  `ipa-latest`**. Point à surveiller au premier passage : le chemin d'export `build/ios/project` sans
  extension (Godot pourrait demander un nom de fichier).
- Le comportement de la voix de synthèse sur iPhone (les à-coups mesurés viennent du moteur de voix de Windows).

## Ce qui reste

- Lancer la compilation iOS (ton accord pour commiter et pousser), installer l'IPA, mesurer sur l'iPhone
  et ajuster `render_scale` si besoin.
- Finitions connues : pieds qui glissent un peu en course, traînée du ballon en « boules ».
