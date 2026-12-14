<!-- PROTOTYPE - NOT FOR PRODUCTION -->
# Game Brief: Find the Space

> Read from the game in `prototypes/find-the-space/` (tag `baseline/find-the-space`), 2026-12-02.
> What the code cannot say is INTENT UNKNOWN. The record of what was read is in `evidence/door.md`.

## In your words
Un jeu de football pour enfants qui leur apprend où se placer sur le terrain.
L'enfant tape son prénom, choisit 5, 8 ou 11 contre 11 et un poste, puis décide
vite quand ouvrir ou fermer le jeu. Langues : flamand et français.
*(from CLAUDE.md, the project's description)*

**Pitch:** Apprendre à un enfant à « trouver l'espace » : on a le ballon, on ouvre ; ils l'ont, on ferme, et vite. *(inferred (strong))*

**Genre:** jeu éducatif de placement tactique, football en 3D *(inferred (strong))*

**Controls:** toucher le terrain pour se placer (match en direct : glisser le doigt pour courir) ; boutons OUVRIR / FERMER au niveau 1 ; toucher un anneau au niveau 2. *(inferred (strong))*

**Question:**

**Hooks:** une seule règle à retenir (OUVRIR / FERMER) ; un match en direct qui ne s'arrête jamais ; son propre joueur et son maillot. *(guessed)*

**Intent:**

## Look and references
- Look: stade en 3D la nuit, tribunes pleines de supporters de toutes les couleurs, pelouse rayée, joueurs dessinés (peau, coiffure, maillot) ; interface en verre sombre, titre italique blanc et orange. *(inferred (strong))*
- References:
- View: 3D · Camera: perspective, au-dessus du terrain en match ; caméra sur le joueur dans le menu *(inferred (strong))*

## First minute
Choisir ou créer un joueur (prénom, équipe, maillot, look, langue) → format 5/8/11 → poste sur un mini-terrain → niveau. La première fois, 4 écrans d'intro lus à voix haute (« Qui a le ballon ? », OUVRIR, FERMER, « Décide vite ! »), puis le niveau 1 : regarder qui a le ballon et toucher OUVRIR ou FERMER avant que la barre se vide. *(inferred (strong))*

## Challenge
Une barre de temps par situation : 3 s puis 2,2 s au niveau 1, et ça accélère pendant le match. Trop lent, mauvais choix ou mauvaise place : l'adversaire peut marquer. Les niveaux suivants demandent de toucher la place exacte, puis de courir en continu dans le match en direct (30 phases, deux mi-temps). La vitesse s'adapte, et une zone jaune d'aide apparaît après 2 erreurs. *(inferred (strong))*

## Core loop
- Voir qui a le ballon → choisir OUVRIR/FERMER ou toucher sa place → explication de la bonne réponse (« Pourquoi ? ») → situation suivante
- Fin de match : score, étoiles, note sur 10, leçons retenues → trophées, nouveaux maillots → rejouer ou changer de poste

## Goal & fail state
- But : bien se placer dans le plus de situations possible et gagner le match ; 3 étoiles à partir de 70 % des points.
- Le match finit après 8 situations (30 en direct) : gagné, nul ou perdu selon les buts. Rien ne bloque l'enfant à part la limite quotidienne fixée par le parent.

## Features
- [x] Joueurs multiples, sauvegardés sur l'appareil (prénom, équipe, look, langue)
- [x] Flamand et français, avec voix lue (fr-BE / nl-BE)
- [x] 5, 8 et 11 contre 11, choix du poste sur un mini-terrain
- [x] 4 niveaux : Ouvrir ou fermer ?, Choisis ta place, Vrai match, Match en direct
- [x] Entraînement par thème (points faibles, pressing à deux, une-deux, repli, coups de pied arrêtés) et défi du jour
- [x] Trophées (6 coupes), maillots débloqués, étoiles, note sur 10, partage du résultat
- [x] Mode coach : le coach crée ses situations et les envoie par lien ; espace parents protégé par un code ; limite de matchs par jour
- [x] V2 · Moteur « lecture du jeu » : ligne de passe, espace libre, distance au ballon, hors-jeu, largeur, profondeur, triangles ; chaque erreur expliquée en une phrase *(you said: « expliquer les erreurs plutôt que Mauvaise réponse »)*
- [x] V2 · 7 exercices : Trouver l'espace, Se démarquer, Proposer une solution, Largeur, Profondeur, Anticiper, Jeu collectif ; carte d'objectif, difficulté qui monte, aides qui disparaissent, zones vertes des bons espaces *(you said)*
- [x] V2 · Caméra qui cadre l'action pendant la décision ; progression tactique par compétence *(you said)*
- [x] V2 · Rendu : couleurs plus profondes, joueurs plus grands, caméra qui cadre l'action *(you said: priorité 1)* — modèles 3D gardés tels quels
- [x] V2 · Refonte des menus : cartes joueur, tableau tactique, hub des défis, animations d'entrée *(you said)* — statistiques parents et éditeur du coach pas encore
- [x] V2 · Reportée dans `src/game.html` (l'app iPhone), réglages intégrés, sans panneau

## Keep
-

## Avoid
-

## Out of scope
-

## Build order
1. Le jeu tel qu'importé (tout ce qui est `[x]` ci-dessus).
2. V2 pédagogie : moteur de lecture du jeu et 7 exercices (fait).
3. V2 graphisme : joueurs, terrain, éclairage, puis menus.
4. V2 dans l'app iPhone.

---
**Kill condition:**

**Who it's for / what they feel:** les enfants qui jouent au foot en club, en Belgique ; se sentir « chef du terrain ». *(guessed)*

**Games you love / don't:**
