# Étape 3 — Prototype graphique manga (bilan)

Date : 2026-12-11. Statut : **à valider par l'utilisateur** avant de généraliser (étape 4).

## Ce qui a été fait

| Pièce | Fichier(s) | État |
|---|---|---|
| Corps de base (Quaternius, CC0), homme et femme | `assets/characters/quaternius/` | Importés, textures réalistes retirées |
| 35 animations (10 captures du jeu web + 25 gestes de foot) | `tools/dev/build_animation_library.gd`, `src/godot/data/animations.json` → `assets/characters/animations/football_library.res` | Construites, vérifiées en image |
| Instant de contact avec le ballon par geste | `animations.json` (`contact`) → `MangaRig.contact_fraction()` | Testé |
| Rendu manga : 2 tons francs, reflet de contour, encrage en pixels écran | `src/godot/shaders/toon_body.gdshader`, `toon_outline.gdshader`, `toon_hair.gdshader` | En place |
| Maillot peint (écharpe, rayures, cerceaux), short, chaussettes, numéro dans le dos, gants du gardien, maillot de gardien | `toon_body.gdshader`, `kit_mesh.gd`, `teams.json` (`keeper`) | En place, bords nets (calcul au pixel) |
| Visage manga peint (4 formes d'yeux, 3 sourcils, 6 expressions, pansement de nez) | `face_painter.gd` (SVG → texture → décalque sur la tête) | En place, testé |
| 9 coiffures manga générées par le code + bandeau | `hair_builder.gd` | En place, testé |
| Brassard de capitaine, poignets éponge | `manga_rig.gd` | En place |
| Rig complet branché sur `PlayerCharacter` | `manga_rig.gd` (AnimationTree : course mélangée + actions étirées à la durée voulue) | Testé |
| Stade : pelouse tondue et lignes, but et filet, panneaux de marques inventées, tribunes animées | `manga_stadium.gd`, `pitch_grass/goal_net/crowd/ball.gdshader` | En place |
| Aura en flammes (transparente au centre), échelle des effets | `aura.gdshader`, `vfx_library.gd` (`effect_scale`) | En place |
| Sons des 7 familles de techniques, créés par le code | `match_audio.gd` (`play_technique`) | Testé (audibles) |
| Terrain de test jouable (portrait 390×844) | `src/godot/scenes/dev/manga_pitch_demo.tscn` | Fonctionne |

## Ce qui fonctionne réellement (vérifié)

- 56 tests unitaires passent (19 nouveaux : zones du maillot, visages, coiffures, rig, sons, données).
- Test de fumée des écrans existants : 216 chargements OK (12 écrans × 3 formats × 3 tailles × 2 langues).
- Scène de test : course, passe aller-retour, tir arrêté par le gardien, jauge d'Esprit remplie par les
  « bonnes places », Frappe Météore complète (plan visage → contre-plongée → poursuite du ballon,
  ralenti, aura, cri, flash d'impact, traînée, lignes de vitesse, son, but, célébration),
  Main de Granit du gardien, les 16 techniques sélectionnables, bascule FR/NL.
- Captures conservées : `production/qa/evidence/step3/` (équipes complètes, visages et expressions,
  dos et numéros, gestes) et `production/qa/evidence/step3/demo/` (13 moments de la scène de test).

## Ce qui reste (étape 4 et finitions)

- Intégrer les personnages et le stade dans le vrai match (`live_match.gd`) et brancher la jauge sur les
  vraies réponses de placement ; avatar de l'enfant (corps, coiffure, peau depuis son profil).
- Porter le contenu manquant du jeu web (situations, trophées, mini-jeux de gestes, tenues), nouvelle interface.
- Finitions visuelles : petites marques claires sur le haut des manches ; traînée du ballon encore en
  « boules » ; pieds qui glissent un peu en course (vitesse d'animation non calée sur la vitesse réelle).
- Les 25 gestes de foot sont des poses clés (plus raides que de la vraie capture de mouvement).

## Problèmes rencontrés

- La bibliothèque d'animations Quaternius (`AnimationLibrary_Godot_Standard.glb`) n'est pas sur le disque :
  seules les 10 captures du jeu web étaient disponibles, le reste a été créé en poses clés.
- Le corps féminin portait des canaux de données inutilisés qui bloquaient la préparation du maillot (corrigé).
- Ombres en pointillés (filtre d'ombre doux + aplats) : ombres dures pour le style manga (à reporter dans
  les réglages du projet à l'étape 4).
- Les effets étaient dimensionnés pour l'ancien monde (joueurs ~3 unités) : ajout d'une échelle.
- L'outil de capture Godot (fenêtré, `-s`) s'est arrêté sans message 2 fois sur ~15 lancements au démarrage ;
  le jeu lui-même n'est pas concerné, relancer suffit.
- Non mesuré : performances et rendu des décalques (visages) sur un vrai iPhone — à faire à l'étape 5.

## Lancer la scène de test

```
"<Godot console exe>" --path . res://src/godot/scenes/dev/manga_pitch_demo.tscn
```
