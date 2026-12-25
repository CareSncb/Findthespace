# Mini Sculpteurs

Atelier de figurines pour iPhone et iPad. L’enfant choisit un avatar, le poussin pour les étapes guidées ou la fusée pour l’atelier libre. Il peut aussi reprendre un jouet dans sa galerie. L’étoile ouvre le podium. « Donner à papa » place la création dans la liste parentale.

## Conception 3D avancée

Maintenir le cadenas pendant trois secondes, répondre à la multiplication, puis ouvrir **Conception 3D avancée**. La création de pièces techniques reste dans l’espace parent. Les deux parcours enfants sont conservés. Les outils avancés utilisent des cotes en millimètres et des angles en degrés.

### Premier projet

1. Ouvrir la bride réglable. Tourner avec un doigt et zoomer avec deux. Choisir **Haut**, **Face**, **Droite** ou **Iso** pour recadrer. Toucher deux points affiche la distance droite entre les points de surface touchés. Pour la précision, éditer les valeurs des opérations.
2. Dans **Cotes**, passer de `rayon = 32` à `rayon = 36`. Le diamètre passe de 64 à 72 mm et le cercle de six trous suit le changement. Les variables utilisent des noms sans espace ni accent. Les expressions admettent les parenthèses, pi et les quatre opérations. Une variable peut utiliser celles des lignes précédentes.
3. Dans la frise du bas, sélectionner une opération pour modifier ses cotes. La déplacer, la suspendre ou la dupliquer dans **Historique**. Une étape impossible est signalée et l’aperçu précédent reste visible. Corriger l’étape ou revenir en arrière avant d’exporter.
4. **＋ Projet** propose une page vide, une copie, un fichier JSON ou cinq modèles. Pour une esquisse, utiliser **Construire → Esquisse extrudée → Modifier le profil**. Toucher la grille ajoute un sommet, le glisser le positionne et les champs X et Y affinent sa position. Le profil se ferme automatiquement. En mode Bézier, les points alternent entre contrôle et extrémité. La révolution utilise le plan XZ et tourne autour de Z.
5. Pour une pièce indépendante, utiliser le mode **Corps séparé** sur la nouvelle forme. Dans **Corps**, sélectionner une pièce, la déplacer, l’aligner sur une autre, les combiner ou mesurer les interférences. L’alignement utilise les centres et les extrémités des boîtes englobantes. Le perçage au point utilise les coordonnées et la normale capturées au toucher. Il faut le repositionner si une modification antérieure déplace cette face.
6. Pour personnaliser une figurine reçue, créer **Socle à suspendre** puis revenir dans **Parent**. Sur la fiche du jouet, sélectionner ce **Projet CAO** et **Fusionner**. Le socle se place à Z = 0. Le mode **Creuser** retire au contraire les volumes du projet. Les modifications du projet lié sont prises en compte au prochain calcul. Pour retrouver le jouet initial, choisir **Aucun**. L’aperçu de la fiche parent est celui de la combinaison. Les ateliers enfants conservent le modèle d’origine.

### Fichiers et contrôles

- **STEP** pour les solides CAO et **Plan SVG** pour les traits visibles en vue de dessus. Le STEP ne contient pas la frise des opérations. Le JSON de projet la conserve. Importer un solide STEP depuis Construire. Importer le JSON depuis ＋ Projet.
- **3MF** reprend les couleurs et les numéros de filament des corps. Aux intersections de corps distincts, le premier conserve le volume commun. **STL** fusionne les volumes. Un assemblage peut comporter plusieurs solides indépendants. Les fonctions de renforcement du mode enfant ne s’appliquent pas aux opérations CAO. Vérifier la stabilité, les parois, les jeux et le tranchage. Les exports de la fiche parent incluent la figurine et sa modification.
- La sauvegarde générale contient projets et figurines. Pour ménager la mémoire mobile, limite de 2 Mo par STEP, environ 3,9 millions de caractères pour enregistrer l’ensemble depuis l’atelier, 150 opérations, 48 occurrences par forme, 20 corps pour l’analyse de collision. Les calculs ont un délai de 60 secondes.
- Le Worker CAO charge localement Replicad et son module WebAssembly OpenCascade à la demande. Le second moteur, Manifold, vérifie les maillages destinés à l’impression. Les licences sont incluses sous `public`. Sources de [Replicad et de sa configuration OpenCascade](https://github.com/sgenoud/replicad), versions épinglées dans le lockfile. Pour remplacer le module local, reconstruire le paquet compatible, changer la dépendance replicad-opencascadejs puis refaire le build. Le simulateur effectue un essai d’export STEP en plus de l’essai de figurine.
- L’atelier couvre la modélisation de solides et le positionnement statique. La roue à dents trapézoïdales et le filet rond sont destinés aux maquettes. Il n’y a pas de solveur général de contraintes d’esquisse, de liaisons cinématiques, de gestion de tôlerie, d’analyse par éléments finis, de circuits électroniques, de FAO ou de lecture F3D.

## Essayer sous Windows

Installer Node.js 24 et pnpm 11.25.0. Depuis le dépôt dans PowerShell, exécuter

```powershell
Set-Location MiniSculpteurs
pnpm install --frozen-lockfile
pnpm dev
```

Ouvrir l’adresse locale affichée. Dans un deuxième terminal à la même adresse de dossier, lancer les contrôles

```powershell
pnpm exec playwright install webkit
pnpm check
pnpm e2e
```

Le navigateur télécharge les fichiers au lieu d’ouvrir la feuille iOS. Le premier appui sur le haut-parleur peut être nécessaire sur le Web. Les captures WebKit restent dans `test-results`. Le serveur de développement nécessite Windows. L’IPA contient le build de production et fonctionne indépendamment du PC.

## Compiler et récupérer l’IPA

Le workflow [Mini Sculpteurs](../.github/workflows/mini.yml) produit un paquet universel arm64 non signé. Il génère un projet Capacitor neuf, applique les choix iOS de `native.mjs`, vérifie l’archive extraite et joint les captures aux artefacts. La configuration du bundle se trouve uniquement dans `capacitor.config.json`, champ `appId`. La famille 1,2 et les orientations proviennent du modèle Capacitor épinglé. Le build vérifie les deux familles dans le plist final.

Dans [GitHub Actions](https://github.com/CareSncb/Findthespace/actions/workflows/mini.yml), choisir le run de compilation voulu et télécharger l’artefact **MiniSculpteurs**. Décompresser le ZIP une fois pour obtenir **MiniSculpteurs.ipa**. Une connexion GitHub peut être nécessaire. Pour télécharger depuis Windows avec GitHub CLI authentifié

```powershell
$repo = 'CareSncb/Findthespace'
gh run list --repo $repo --branch build/mini-sculpteurs --limit 5
$run = Read-Host 'Identifiant du run à télécharger'
gh run download $run --repo $repo --name MiniSculpteurs --dir .\livraison
```

Le bouton manuel GitHub nécessite que le workflow existe sur la branche par défaut. Une fois le workflow intégré à cette branche, utiliser **Run workflow** ou

```powershell
gh workflow run mini.yml --repo CareSncb/Findthespace --ref build/mini-sculpteurs
```

Un tag `v*` sur un commit contenant le workflow déclenche également la compilation et publie une Release avec l’IPA. Ne créer ce tag que pour une publication voulue. Aucun certificat ni secret de signature ne fait partie du dépôt.

## Installer et mettre à jour

1. Dans l’outil de sideload choisi sur Windows, sélectionner l’appareil connecté puis le fichier IPA. Signer avec sa propre identité Apple. Suivre sur l’appareil les demandes de confiance et d’activation du mode développeur si elles apparaissent.
2. Vérifier l’identifiant **effectivement signé**. Certains outils le modifient. Garder la même équipe, le même identifiant et la même méthode de signature pour les renouvellements.
3. Avant mise à jour, maintenir le cadenas trois secondes, résoudre la multiplication et choisir **Sauvegarder**. Garder le JSON hors du dossier de l’app. Installer par-dessus la version existante sans la désinstaller. Vérifier les galeries après mise à jour et utiliser **Restaurer** si nécessaire. Une suppression de l’app peut effacer ses données.
4. Dans Fichiers, consulter **Sur mon iPhone** ou **Sur mon iPad**, puis **Mini Sculpteurs**. Le document `MiniSculpteurs.json` contient toutes les galeries, les statuts et les affectations. Les exports sont également écrits dans Documents avant partage.

## Imprimer sur H3C

Dans l’espace parent, choisir le modèle. Régler la hauteur puis quitter le champ. La valeur initiale est de 60 mm, les limites de 40 et 150 mm. Les dimensions incluent la base et la plaque. Le volume est celui du solide plein. Il ne prédit pas la consommation après tranchage. Le rapport signale les faces descendantes au-delà de 50°. La réparation conserve une copie en galerie, recentre les attaches, lisse le modelage et comble les trous. Comparer le résultat avant de l’utiliser.

Associer chaque teinte au numéro de filament voulu. Partager le 3MF pour conserver les parties ou le STL pour une seule matière. Dans Bambu Studio, utiliser le profil réel de la H3C et les filaments disponibles. Garder un objet avec plusieurs parties. Vérifier les numéros dans la liste des parties et régler les teintes du projet si nécessaire. Les couleurs standard et les affectations sont incorporées au modèle. Aucune configuration machine, température ni trajectoire n’est générée.

Inspecter la première couche, les zones fines, les supports, les changements d’outil et la purge dans l’aperçu tranché. Contrôler la résistance des attaches et les arêtes après retrait des supports avant de confier la figurine à un enfant.

## Choix et limites

- React, TypeScript strict, Vite et Zustand. La scène Three.js via React Three Fiber partage les paramètres des formes avec le moteur. Quinze familles de six variantes paramétriques, six avatars à couleurs fixes, neuf teintes et 80 étapes d’historique par session. Les rubans d’outils défilent. Le ventre sert de racine. Il faut retirer les pièces attachées avant de le supprimer. La page vide reçoit d’abord une forme centrale.
- Les doigts déplacent les éléments sur leur support. Pincer depuis une pièce la redimensionne et la tourne. Pincer depuis le fond règle la caméra. Le pinceau déforme localement la profondeur. Les miniatures sont des projections simplifiées. Le socle, le trou et le texte à l’écran sont indicatifs. Les lettres A à Z sont converties en relief sur une plaque, sur huit caractères au plus.
- Manifold WASM s’exécute dans un Worker dédié. Lecture directe du binaire local en ArrayBuffer pour éviter une dépendance au type MIME de WKWebView. Au lancement natif, un export témoin écrit un résultat dans le cache. Les simulateurs vérifient ce témoin. La synthèse utilise la voix française d’iOS et les polices système. Le petit son est embarqué. Pas de service de données distant.
- L’export en millimètres place le dessous à Z nul et centre la boîte englobante. Un socle plat systématique couvre les appuis. Les volumes sont découpés par priorité, détails puis accessoires puis corps. Un volume par teinte peut contenir plusieurs régions fermées. Les diamètres sont contraints sur les formes paramétriques. La pénétration est échantillonnée dans les intersections. Ce contrôle ne certifie pas toutes les épaisseurs locales après déformation, évidement et découpe. Il ne remplace pas un essai mécanique.
- Le stockage versionné utilise une copie locale immédiate et des écritures ordonnées dans Documents. La migration v1 ajoute les valeurs par défaut de la v2. Le remplacement par un fichier de sauvegarde demande confirmation.
- Les tests reconstruisent les maillages depuis le STL et le 3MF, comparent les volumes et évaluent les intersections. Le jeu aléatoire est reproductible. Il ne couvre pas toutes les combinaisons possibles.
- Essai de référence sous Windows avec Bambu Studio 02.09.02.65 en ligne de commande sur le chat LEO. Après import et réexport, cinq parties dans un objet, hauteur 60,001 mm, affectations 4, 7, 3, 1, 2 et compteurs de réparation nuls. La palette du projet réexporté contenait seulement la couleur par défaut du logiciel. Contrôler les bobines dans l’interface.

## Liste de contrôle réelle

- [ ] Signer, installer et ouvrir sur iPhone et iPad en mode avion dès le premier lancement. Vérifier les voix françaises, le son, la vibration et les quatre affichages.
- [ ] Laisser un enfant de cinq ans terminer un jouet sans lecture et mesurer le temps. Objectif inférieur à cinq minutes.
- [ ] Tester les gestes simultanés, la poubelle, l’annulation, le passage en arrière-plan, le redémarrage et une mise à jour signée sur la même installation.
- [ ] Mesurer la fluidité avec quarante pièces sur iPhone 15 Pro Max. Vérifier la reprise après pression mémoire.
- [ ] Essayer Fichiers et AirDrop. Sauvegarder puis restaurer les galeries et vérifier les statuts.
- [ ] Contrôler les teintes et les volumes dans Bambu Studio sur le profil H3C. Trancher et imprimer un petit exemplaire avant une série.

