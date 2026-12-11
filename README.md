# Find The Space

Jeu de football pédagogique natif, développé avec Godot 4.7.2 et GDScript. Le jeu apprend aux enfants à lire le placement, créer de l’espace et choisir quand soutenir ou fermer le jeu. Les langues disponibles sont le français et le néerlandais.

## Projet iPhone

Le projet Godot se trouve à la racine. Il démarre sur `src/godot/scenes/main.tscn` et vise une interface portrait (390 × 844 comme taille de conception, mise à l’échelle par Godot). Ouvrir le dossier du projet avec Godot 4.7.2.

L’export iOS et la compilation Xcode sont configurés dans `.github/workflows/ios.yml` sur un runner macOS. Le workflow produit un IPA non signé ; une signature Apple est nécessaire pour installer l’application sur un iPhone. Cette compilation ne peut pas être exécutée sur Windows sans runner macOS.

## Référence historique

`src/game.html` est l’ancienne version navigateur conservée comme référence de contenu et de comportement. La livraison visée est l’application Godot pour iPhone.

## État de la refonte

La configuration portrait, le thème partagé, l’illustration d’accueil, les premières animations et les commandes de volume sont en place. Les limites de validation et les travaux encore à réaliser sont consignés dans [le rapport de refonte](docs/migration/refonte-portrait.md).
