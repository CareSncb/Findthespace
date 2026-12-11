# Audit — refonte « football manga » de Find The Space (étape 1)

Date : 2026-12-11. Aucun fichier de jeu n'a été modifié pendant cet audit.

## 1. Ce qu'est le jeu aujourd'hui

Find The Space est un jeu de **placement** pour enfants : l'enfant crée un profil
(prénom, teint, coiffure, maillot), choisit 5, 8 ou 11 contre 11 et un poste, puis
décide vite où se placer (« ouvrir » quand son équipe a le ballon, « fermer » quand
elle le perd). Langues : français et néerlandais.

Il existe en deux versions :

| | Jeu web historique (`src/game.html`, 417 Ko) | Refonte Godot 4.7.2 (`src/godot/`, ~5 900 lignes GDScript) |
|---|---|---|
| Statut | Version publiée (`gh-pages`, app Capacitor) | Première version commitée sur `ios-app` (2026-12-10) ; version plus avancée non commitée sur `game-studios` |
| Écran | Paysage/portrait web | iPhone portrait 390×844 |
| Joueurs 3D | Corps riggés Quaternius (CC0) + 70 clips mocap (CC0) | **Capsules et sphères** (primitives) |
| Modes | 7 niveaux (ouvrir/fermer, choisir sa place, vrai match, match direct, thème, coach, exercice) | 5 modes de match + exercices + coach |
| Situations tactiques | ~77 situations (`SITS`) | 24 de base + ~19 thématiques |
| Trophées | ~50 coupes (général, par poste bronze/argent/or, difficiles, direct, gestes, extra) | 4 paliers d'étoiles |
| Gestes techniques | 6 mini-jeux : Passement, Crochet Cruyff, Élastique, Petit pont, Roulette, Sombrero | Non portés |
| Maillots | 6 (débloqués à 0/2/4/7/10/15 victoires) | 4 + 3 alternatifs (3/10/25 étoiles) |
| Audio | Voix parentale enregistrée, sons web | Musique/effets procéduraux, TTS système |
| Parents/coach | PIN 0000, éditeur de séries `coach=` | Porté et enrichi (quota, sauvegarde, rapport) |

La refonte Godot existante a une base solide sur la **logique** (profils, progression,
historique de 80 séances, espace parents, éditeur coach, 216 instanciations d'écran
vérifiées) mais elle est faible exactement là où ta mission porte : les joueurs sont
des bonshommes en primitives, sans squelette ni animation réelle.

## 2. Écarts entre la mission et le projet réel

**Il n'y a pas 49 boxeurs ni 49 joueurs dans le jeu.** Le nombre 49 apparaît une
seule fois dans le dépôt : c'est le nombre d'agents Claude décrit dans `CLAUDE.md`.
Le jeu ne contient ni boxeurs, ni combats, ni personnages nommés avec statistiques
individuelles. Les « personnages » sont :

- l'avatar de l'enfant (personnalisable) ;
- des coéquipiers et adversaires anonymes, placés par la tactique ;
- 5 « identités de poste » nommées dans les trophées : Gant d'Or (gardien),
  Le Roc (défenseur), Fusée Gauche, Fusée Droite, Renard des Surfaces (attaquant).

Ce qui correspond à « techniques existantes » : les **6 gestes techniques** du jeu web.
Ce qui correspond à « statistiques / progression » : étoiles, trophées, statistiques
par poste et par format, historique, temps de décision.

**Tension de fond.** La mission décrit un jeu d'action spectaculaire (tirs surpuissants,
duels, arrêts de gardien). Le jeu actuel enseigne le placement sans ballon. Si on
remplace l'un par l'autre, on perd le but pédagogique. Proposition : le spectacle
**récompense** le bon placement (voir §5).

Vérifié sur GitHub (`CareSncb/Findthespace`) : c'est bien le jeu de placement. Branches :
`main` (commit initial), `gh-pages` (version navigateur), `ios-app` (Godot + CI iOS),
`game-studios` (cette copie), et quatre branches `claude/*` d'essais graphiques de
novembre. Aucune ne contient de boxeurs ni 49 joueurs.

**Décision (2026-12-11)** : casting = **équipes nommées complètes** — des équipes
originales de joueurs nommés, chacun avec fiche, statistiques et style propres.

## 3. Ressources réutilisables

- **Toute la logique Godot** : `session_data.gd`, `scenario_data.gd`, `tactical_rules.gd`
  (règles), `coach_series_data.gd`, `localization.gd`, `match_audio.gd`, sauvegardes,
  espace parents, banc de tests `tools/godot_smoke_screens.gd`.
- **Contenus du jeu web à porter** : les ~34 situations manquantes, ~46 trophées,
  6 gestes, 6 maillots, 7 exercices (`DRILLS`), 5 thèmes.
- **Corps et animations CC0 Quaternius** : le pack *Universal Base Characters* existe en
  variante « Godot - UE » et le *Universal Animation Library* en `.glb` Godot. Ils se
  chargent directement dans Godot (les fichiers sources ne sont pas dans le dépôt ;
  `tools/body-convert.py` indique qu'ils étaient sur ton disque).
- **Illustrations originales** : `assets/find_the_space/hero_match_anime.png`,
  `training_run_banner.png`.
- **Godot 4.7.2** : `C:\Users\perce\Downloads\Godot_v4.7.2-stable_win64.exe\` (versions
  normale et console).

## 4. Ce qui est réaliste, et ce qui ne l'est pas

Faisable dans ce projet, par du code et des shaders :

- Rendu **cel-shading** (2–3 tons) + **contour encré**, ombres franches, reflets
  de cheveux en aplats : c'est ce qui fait passer un modèle 3D au « look anime ».
- Corps riggés réels (Quaternius) avec proportions sportives modifiées par os
  (jambes longues, torse en V), **visages expressifs par textures** échangeables
  (yeux grands, sourcils, bouche : neutre, concentré, cri, joie, déception), mèches
  de cheveux en pointes modélisées par code.
- Animations : machine à états + `AnimationTree` avec fondus (course, virage, arrêt,
  contrôle, passe, frappe, tacle, réaction, célébration) à partir des clips CC0,
  plus des poses exagérées ajoutées par code (inclinaison, étirement, « smear »).
- Effets manga : lignes de vitesse, cadres d'impact noir/blanc, trame, zoom
  dramatique, ralenti, traînée du ballon, aura, onomatopées originales, caméra
  cinématique courte.
- Stade : pelouse rayée par shader, public animé en `MultiMesh`, éclairage
  « fin d'après-midi », poussière, tout dans le budget mobile.

Hors de portée sans artiste ou sans ressources externes :

- Des modèles 3D **dessinés à la main** au niveau d'un jeu commercial japonais : je
  peux faire un style cohérent et soigné, pas l'équivalent d'une équipe d'artistes.
- **Musique orchestrale « épique » originale** : je peux composer par code (synthèse,
  arrangements), ou intégrer une bibliothèque libre de droits si tu m'autorises à
  télécharger un pack précis.
- **Test sur iPhone** : pas de Mac ici. La CI `ios.yml` de `ios-app` exporte déjà
  le projet Godot et compile une IPA sur un runner macOS ; elle ne contient pas
  encore le travail non commité de `game-studios`.

## 5. Proposition de conception : le placement déclenche le spectacle

1. L'enfant joue comme aujourd'hui : il se place (ouvrir/fermer, choisir sa place,
   match direct).
2. Chaque bon placement remplit une jauge d'**Esprit** (fighting spirit).
3. Jauge pleine : l'action suivante (passe reçue grâce au démarquage, interception
   grâce au bon repli, tir après un appel) devient une **technique spéciale** avec
   cinématique courte, cri, effets et son propre.
4. Les techniques se débloquent par la progression existante (étoiles, trophées par
   poste) ; les 6 gestes du jeu web deviennent des dribbles spéciaux jouables.
5. Équipes nommées complètes (décision du 2026-12-11) : des équipes originales,
   chaque joueur avec nom, visage, coiffure, morphologie, fiche, statistiques et
   technique signature. Les 5 identités de poste (Gant d'Or, Le Roc, Fusée Gauche,
   Fusée Droite, Renard des Surfaces) deviennent les capitaines/mentors de poste.
   L'avatar de l'enfant reste le joueur contrôlé, intégré à son équipe.

## 6. Plan de migration proposé

| Étape | Contenu | Preuve attendue |
|---|---|---|
| 2. Architecture | `PlayerCharacter` (scène réutilisable : corps, visage, cheveux, tenue, état), `PlayerData` (Resource), `TeamData`, `TechniqueData` (Resource : anim, VFX, son, caméra), `MatchDirector` (caméra + cinématiques), `VfxLibrary`, `BallPhysics` ; les règles tactiques existantes restent la source de vérité | Tests de smoke existants verts + nouveaux tests de données |
| 3. Prototype graphique | Un joueur cel-shadé animé (course, virage, contrôle, frappe, célébration), une technique spéciale complète, un terrain de test | Captures + courte vidéo, ta validation avant de généraliser |
| 4. Reconstruction | Avatar enfant + coéquipiers/adversaires dans le nouveau style ; 5 rivaux ; port des situations, trophées, gestes et maillots manquants ; nouvelle UI manga ; audio | Captures par écran, tests par système |
| 5. Tests et optimisation | Collisions ballon/joueurs, 60 i/s visé sur iPhone 11 (22 joueurs en 11v11), workflow CI Godot iOS | Profil de performance, IPA produite par la CI |

Point d'arrêt : je présente l'étape 3 (un joueur, une technique, un terrain) avant
d'industrialiser, comme la mission le demande.
