# Refonte iPhone portrait — état vérifiable

## Changements réalisés

- Configuration Godot avec portrait, dimensions de conception 390 × 844 et mise à l’échelle des contrôles.
- Preset iOS ciblant la famille iPhone, avec `UISupportedInterfaceOrientations~iphone` limité à `UIInterfaceOrientationPortrait` dans le plist exporté.
- Les captures de revue stockées dans `docs/migration/evidence/` sont exclues des ressources du paquet iOS.
- Adaptation des marges d’interface aux zones sûres iOS, calculée depuis la zone sûre d’affichage et appliquée aux panneaux/scrolls plein écran ; les fonds et le terrain restent plein écran.
- Viewports tactiques et cadrage 3D adaptés au format portrait pour éviter d’étirer une scène de match paysage.
- Thème commun : palette nuit et terrain, boutons tactiles avec états visibles, panneaux arrondis et contraste renforcé.
- Fondu d’entrée appliqué aux écrans ouverts par le contrôleur principal, y compris les résultats.
- Illustration originale portrait de match en style anime sportif, intégrée comme décor du hub ; l’illustration vectorielle initiale reste dans les ressources du projet.
- Accueil : retours à la ligne sur le titre, le résumé du profil et les sous-titres des modes ; boutons des modes agrandis pour le tactile et adaptés à la hauteur du texte.
- Illustration originale de course et de démarquage, intégrée au hub des entraînements pour rendre immédiatement lisible le thème du soutien sans ballon.
- Boucle musicale synthétisée en jeu et sons de réussite/erreur, avec curseurs de volume pour musique et effets.
- Deux thèmes musicaux originaux générés en boucles de quatre secondes, avec mélodie, accords, basse et percussion synthétique distincts pour les menus et le match.
- Signaux audio synthétiques pour ballon, réussite, erreur, but et coup de sifflet de mi-temps.
- Ambiance de stade synthétique discrète, réglée avec le volume des effets.
- Lecture TTS système des retours de jeu en français ou néerlandais, désactivable depuis les commandes audio ; la voix disponible dépend de l’appareil.
- Personnages de match enrichis (tenue, visage, cheveux, membres), rebond d’attente et gradins en 3D dans les scènes tactiques partagées.
- Ballon 3D détaillé et réutilisé dans les modes tactiques et le premier exercice.
- Dans le match en direct : légère inclinaison du personnage lorsqu’il court, son de ballon pendant le déplacement et animation du score lors d’un but.
- Dans le match en direct : animation de frappe, trajectoire aérienne de passe/tir vers la cible ou le but et célébration avec saut et bras levés.
- Match en direct : en-tête resserré sur une rangée mode/commandes audio, prénom déplacé dessous pour garder les trois interrupteurs visibles en portrait.
- En-tête partagé entre les cinq modes de match : titre adaptable, commandes musique/effets/voix maintenues à 48 × 48 px, profil affiché sur une ligne distincte.
- Exercice « Ouvrir ou fermer ? » : consigne et question adaptées à la largeur, deux réponses larges gardées visibles sous le terrain.
- Après un but, célébration échelonnée des coéquipiers et réaction brève de l’équipe adverse, synchronisées avec l’action du joueur contrôlé.
- Carnet de progression et rapport parent : agrégation des scores par format et poste, avec pourcentage de réussite et nombre de séances récentes.
- Scores d’entraînement contextualisés par format et poste affichés dans le carnet, avec reprise des anciens scores enregistrés sous une clé générale.
- Historique des 30 dernières séances par exercice, format et poste, avec dernière réussite, jauge et tendance depuis la première séance sauvegardée ; les sauvegardes anciennes sans cet historique restent compatibles.
- Effets de lignes de vitesse pendant les courses et flash léger à l’impact d’une action, sans intercepter les gestes de placement.
- Bras et jambes du joueur contrôlé s’animent pendant la course au doigt.
- Le ballon roule et tourne entre les phases, avec un son de passe.
- Réglages musique/effets conservés entre les lancements et caméra qui suit doucement le joueur en match direct.
- Commandes tactiles de coupure/rétablissement musique et effets disponibles dans l’en-tête des cinq modes de jeu.
- Son de touche appliqué aux boutons des écrans via le contrôleur d’interface.
- Le README décrit maintenant le projet Godot et le rôle de l’ancien jeu HTML.
- Écran de fin enrichi d’une note tactique sur 10, calculée depuis les bonnes décisions.
- Personnalisation de profil reprise : quatre teints, trois coiffures et quatre maillots, enregistrés dans la sauvegarde et appliqués au joueur choisi.
- Progression native par joueur : 0 à 3 étoiles selon le score (seuils 20 %, 45 % et 70 %), quatre trophées à seuils explicites (3, 10, 25 et 50 étoiles) et rappel du prochain objectif.
- Carnet de progression : total des matchs, décisions correctes et meilleurs scores par entraînement.
- Partage manuel du résultat : copie d’un résumé bilingue dans le presse-papiers depuis l’écran de fin.
- Espace parents protégé par le code historique `0000` : résumé des résultats, dix dernières séances, erreurs récurrentes, rapport copiable et explication de la conservation locale.
- Limite quotidienne configurable (sans limite, 3, 5, 8 ou 12 séances) qui bloque le lancement d’un nouveau match ou entraînement lorsque le quota est atteint.
- Atelier tactique natif dans l’espace parents : déplacement tactile/glissé des joueurs, changement d’équipe et de porteur, placement d’une cible, consignes FR/NL, jusqu’à 12 situations par série et 20 séries par profil.
- Import et export des séries `coach=` au format historique, contrôle des données importées, sauvegarde locale par profil et lancement des séries dans le vrai match tactique.
- Maillots déverrouillés selon les étoiles cumulées (3, 10 et 25 étoiles pour les trois maillots alternatifs).
- Historique filtrable par format 5/8/11 et par mode, affichant les scores et postes des dix séances récentes correspondant au filtre.
- Conservation des 80 séances les plus récentes, comme le jeu historique, avec résumés agrégés par mode, format et poste.
- Bilans ouvrir/fermer et victoires/nuls/défaites dans les résultats agrégés par mode ; les exercices tactiques comparent les bonnes décisions aux erreurs comme le jeu historique, le mode direct compare les buts.
- Courbe de progression filtrée, avec les taux de réussite des huit dernières séances et un repère de réussite à 70 %.
- Temps moyen de décision affiché dans le carnet, recalculé dans l’historique filtré, exporté dans le rapport coach et conservé dans chaque profil ; les modes à choix mesurent le délai avant réponse et le match direct le délai avant le premier déplacement tactile.
- Sauvegarde/restauration parentale d’un profil par code copiable, avec vérification de version, nom et identifiant du profil et confirmation avant remplacement.
- Réinitialisation de la progression ou suppression d’un profil depuis l’espace parents, avec double confirmation ; l’effacement de progression conserve les séries coach et le quota journalier.
- Après suppression, retour à la sélection des profils restants ou à la création d’un nouveau profil, selon le cas.
- En match direct, animations de courses de soutien, pression sur le porteur et repli pour les équipes sans ballon, avec un signal sonore de soutien ; les retours du jeu peuvent être lus par la voix TTS de l’appareil.

Les profils, langues, choix 5/8/11, exercices, scores et modes existants restent la base du jeu. Le thème s’applique sans réécrire leurs règles.

## Équivalences et écarts de l’ancienne version

- Les mini-jeux de gestes techniques (passements, roulettes, sombreros) de `src/game.html` ne sont pas portés dans l’application native : ils travaillent l’exécution du ballon, alors que le parcours natif reste centré sur le démarquage, les espaces et le placement. Ils restent consultables dans la version HTML conservée.
- Le grand cabinet de trophées et ses défis cumulatifs ne sont pas reproduits un à un. Le natif utilise des étoiles, des paliers de maillots, des exercices ciblés, le défi du jour et des résultats par poste/format ; la collection complète des trophées web n’est donc pas importée.
- L’enregistrement de voix parentale depuis le microphone n’est pas repris. Les consignes passent par la synthèse vocale du système en français ou néerlandais, désactivable ; aucune voix enregistrée n’est conservée.
- Le partage iOS natif et la feuille de partage de l’ancien navigateur ne sont pas présents : les résultats sont copiables dans le presse-papiers. Le lanceur PWA web est hors de la cible iPhone native.

## Vérification

Le dernier passage d’import a également réimporté `training_run_banner.png`, et le smoke confirme que le hub d’entraînement instancie ce TextureRect avec sa texture chargée.

La tentative d’export iOS sur Windows s’est arrêtée avant de générer le projet Xcode : le template `4.7.2.stable/ios.zip` n’est pas installé sous `%APPDATA%/Godot/export_templates`. Le workflow CI présent télécharge les templates sur son runner macOS, mais il n’a pas été déclenché sur ce worktree non commité. Aucun `.xcodeproj`, archive iOS ou IPA n’a été produit dans cette session.

### Captures 390 × 844

Rendu Godot desktop avec profil temporaire isolé ; les captures contrôlent la hiérarchie visuelle et le débordement horizontal du texte. Elles ne constituent pas une validation iPhone.

![Accueil portrait avec menu des modes](evidence/main_hub_390x844.png)

![Hub des exercices avec illustration de démarquage](evidence/training_hub_390x844.png)

![Carnet de progression avec courbe récente, illustré par des données de démonstration](evidence/progress_390x844.png)

![Espace parents après ouverture du code](evidence/parent_390x844.png)

![Match direct en portrait](evidence/live_match_390x844.png)

![Exercice ouvrir ou fermer avec les deux réponses](evidence/open_close_390x844.png)

![Vrai match avec terrain tactique et gradins](evidence/true_match_390x844.png)

### Vérification visuelle sur petits et grands écrans

Ces captures Godot desktop complètent la matrice d’instanciation : accueil FR/NL, entraînement, carnet et exercice « Ouvrir ou fermer ? » aux tailles 375 × 667 et 430 × 932. Elles vérifient le rendu de ces rapports d’écran, sans simuler les découpes ni zones de sécurité propres à un iPhone.

![Accueil français sur un écran portrait compact](evidence/hub_fr_375x667.png)

![Accueil néerlandais sur un écran portrait compact](evidence/hub_nl_375x667.png)

![Exercice ouvrir ou fermer sur un écran portrait compact](evidence/open_close_375x667.png)

![Exercice ouvrir ou fermer sur un écran portrait haut](evidence/open_close_430x932.png)

![Carnet de progression sur un écran portrait compact](evidence/progress_375x667.png)

![Tendances par exercice sur un écran portrait compact](evidence/training_trends_375x667.png)

![Tendances par exercice sur un écran portrait haut](evidence/training_trends_430x932.png)

![Résultats tactiques détaillés sur un écran compact](evidence/mode_summary_375x667.png)

![Résultats tactiques détaillés sur un écran portrait haut](evidence/mode_summary_430x932.png)

Les autres rendus comparatifs sont conservés dans le même dossier : `training_375x667.png`, `training_430x932.png`, `progress_430x932.png`, `hub_fr_430x932.png` et `hub_nl_430x932.png`. Sur 375 × 667, l’exercice faisait passer le libellé de possession sur deux lignes au-dessus des buts. La taille passe maintenant de 30 à 24 px sur cette hauteur ; le libellé tient sur une ligne et les deux réponses restent entièrement visibles.

Le projet a été importé avec Godot 4.7.2. `tools/godot_smoke_screens.tscn` lance le banc dans le contexte normal du projet, contrôle le démarrage de l’application, la configuration portrait du projet et le verrouillage portrait prévu dans le plist iOS, ainsi que le routage après suppression. Le banc vérifie aussi la présence, la durée et les boucles musicales distinctes, ainsi que les effets sonores construits. Il charge ensuite douze écrans pour les formats 5/8/11 joueurs, en français et néerlandais, aux dimensions portrait 390×844, 430×932 et 375×667 : 216 instanciations réussies. Les contrôles ciblés couvrent les seuils d’étoiles et de maillots, les quotas, les filtres et les courbes de progression, l’agrégation des bonnes décisions ouvrir/fermer et des bilans victoire/nul/défaite, le plafond de 80 séances historiques, la moyenne de réaction et le poste affiché, la sérialisation et remise à zéro des statistiques d’entraînement et de temps de décision, le calcul d’insets sûrs, le PIN parental, les animations de passe, but et réactions collectives, les gestes de placement dans l’éditeur coach, l’aller-retour import/export des séries coach pour les trois formats, le rejet de données malformées, la conservation de série dans les données de profil, la sauvegarde/restauration et l’initialisation d’une série 5v5 depuis un profil 11v11. L’écriture de suppression est exercée avec un fichier isolé sous `.godot/` et le test vérifie les routes de l’interface sans effacer le profil réel du poste. Ces tests vérifient la logique et l’instanciation. Des captures 390×844 de l’accueil, du hub d’entraînement, du carnet de progression, de l’espace parents, du match direct, de l’exercice ouvrir/fermer et du vrai match ont été rendues par Godot dans un dossier de données isolé et inspectées visuellement. Des captures supplémentaires de quatre écrans sont disponibles en 375×667 et 430×932 et ont été inspectées ; les nouvelles captures se limitent à des rendus de bureau et ne représentent pas une validation iPhone ni ses zones de sécurité. Les captures des courbes et bilans de progression utilisent des séances synthétiques pour illustrer les données ; elles ne représentent pas une sauvegarde personnelle. Les sous-titres français débordaient horizontalement sur l’accueil et le hub d’entraînement ; les retours à la ligne ont été corrigés et les boutons de mode ont été agrandis. Le titre et les contrôles du match direct débordaient aussi ; le prénom est maintenant placé sous cette rangée. Le banc de démarrage vérifie le retour à la ligne, les cibles de mode du hub, la disposition des contrôles du match direct, les réponses de l’exercice ouvrir/fermer, la taille de son libellé de possession sur 667 px, la progression historique par exercice, le classement coach dans les résultats et la conservation des progrès dans le profil. Les contrôles des statistiques historiques couvrent la lecture des 80 résultats les plus récents, la séparation ouvrir/fermer et les bilans de match. L’export Godot 4.7.2 du preset iOS a maintenant réussi sur Windows avec les templates officiels : le projet Xcode et le plist généré existent dans `build/ios/`, et le plist exporté autorise le portrait pour iPhone et iPad. Godot signale un avertissement bénin de redimensionnement de l’icône 1024×1024 en icône iPhone 180×180. Cela ne compile pas l’application : aucune compilation Xcode, signature, installation ni validation tactile sur iPhone n’a été réalisée. Le parcours et les zones de sécurité restent à vérifier sur appareil ; la compilation/signature iOS reste à effectuer sur macOS/Xcode.

## À faire avant de déclarer la refonte complète

- Compiler et signer le projet Xcode généré sur macOS, puis contrôler le plist compilé, installer sur iPhone et vérifier orientation portrait, zones de sécurité et parcours tactile.
- Vérifier visuellement les écrans sur plusieurs tailles et rapports d’écran iPhone, y compris les zones de sécurité, le texte long en français/néerlandais et les commandes en match.
- Enrichir les réactions individuelles des joueurs et les célébrations ; les réactions au but, les courses de soutien/repli et les lignes de vitesse sont en place, tandis que le rebond d’attente reste simple.
- Ajouter une feuille de partage native iOS ; le jeu propose actuellement la copie du résultat/rapport dans le presse-papiers.
- Revoir le bilan des niveaux tactiques en séance iPhone avec un enfant ; l’équivalence historique classe les décisions justes face aux erreurs, tandis que le match direct compare les buts réels.
- Tester le bouton de suppression de profil dans un parcours visuel interactif ; le writer et le routage après suppression sont testés isolément, sans déclencher le bouton sur des données locales réelles.
- Enregistrer des compositions, bruitages de ballon, ambiance de stade et réactions vocales originales ; la musique et les retours audio actuels sont générés procéduralement/TTS et restent provisoires.
- Tester le parcours complet des exercices et préserver les anciennes sauvegardes et progressions.
