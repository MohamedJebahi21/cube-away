# Conception du mode Multi-face 360°

## Portée et état actuel

Cette conception a été approuvée et implémentée sur la branche `multi-face-view`.
Le catalogue de campagne garde le mode historique par défaut. Trois démonstrations
Multi-face sont accessibles depuis le bouton 6-SIDE du HUD et leur progression reste
séparée des sauvegardes de campagne.

Le projet possède les six vecteurs cardinaux dans `Directions` et `PuzzleGrid.find_blocker()` parcourt le vecteur de sortie sans dépendre de la caméra. `LevelDefinition` applique le mode historique par défaut et valide les normales de face Multi-face, leur perpendicularité et leur exposition. Le calcul de distance et les animations gèrent les six axes dans ce mode. Les démonstrations vivent dans un catalogue séparé. La caméra utilise une orientation quaternion amortie avec lacet autour de l'axe monde vertical et tangage autour du côté écran courant, sans limite aux pôles. La campagne reste à quatre sorties.

## a) Modèle de données

### Mode du niveau

Ajouter à `LevelDefinition` un mode explicite, par exemple `rule_mode`, avec `LEGACY_CARDINAL` comme valeur par défaut et `MULTI_FACE` comme valeur opt-in. Le champ appartient au niveau en mémoire et dans les définitions de niveaux GDScript ; il ne constitue pas un réglage joueur et ne change pas le format de sauvegarde.

Le catalogue et sa copie de cache doivent recopier ce champ. Les 100 niveaux actuels gardent le mode historique par défaut. Le générateur de campagne et les définitions des niveaux 1–5 ne sont pas modifiés dans cette fonctionnalité. Les nouveaux niveaux de démonstration seront définis dans un catalogue distinct du générateur et de la progression de campagne.

### Face et sortie d'une flèche

Chaque cube Multi-face porte le couple suivant :

- `arrow_face`: une des six normales cardinales `+X`, `-X`, `+Y`, `-Y`, `+Z`, `-Z` ;
- `exit_dir`: une des six directions cardinales existantes, conservée comme sortie en espace monde.

La normale de face et la direction de sortie doivent être perpendiculaires : `dot(face_normal, exit_vector) == 0`. Les quatre directions perpendiculaires à chaque normale donnent 24 combinaisons face-sortie. La direction de sortie n'est pas recalculée à partir de la caméra.

Pour un niveau historique, `arrow_face` est implicitement `+Y` et `exit_dir` conserve exactement sa valeur actuelle. Le badge historique et ses quatre directions restent inchangés. L'absence du nouveau champ conserve donc le comportement existant.

### Validation des niveaux Multi-face

La validation Multi-face exige une cellule valide, une sortie cardinale valide, une face cardinale valide, la perpendicularité face-sortie, des identifiants et cellules uniques, des bornes correctes et au moins un cube. Elle exige également que la face choisie soit exposée dans l'occupation initiale : la cellule `cube.cell + arrow_face` doit être vide.

Les règles ne déplacent pas les cubes restants. Une suppression ne peut qu'enlever de l'occupation ; une face exposée au début reste donc exposée pendant toute la partie. Les niveaux rejetés par cette validation ne sont jamais lancés.

## b) Règle de sortie et résolution

Pour les deux modes, le chemin est une suite de cellules `c + d`, `c + 2d`, etc., où `d` est `exit_dir` en coordonnées monde. Le premier cube rencontré bloque la sortie ; le cube quitte le plateau quand le rayon dépasse les bornes fixes. En mode Multi-face, les six directions, dont `+Y` et `-Y`, sont autorisées. En mode historique, l'ensemble autorisé reste `+X`, `-X`, `+Z`, `-Z`.

`PuzzleGrid` demeure l'unique autorité : il reçoit la grille et la cellule, cherche l'obstacle et commit la suppression avant l'animation. Il ne reçoit aucune information de caméra. Le résolveur répète les suppressions des cubes dont le chemin est libre. La monotonie reste vraie avec six directions : supprimer un cube ne peut pas créer un nouvel obstacle. Le résolveur rejette un niveau qui conserve un cycle de dépendances.

L'animation de retrait et le retour de distance de sortie doivent traiter les six axes afin que le maillage quitte réellement le plateau dans la direction de la flèche. Les effets restent sur le nœud visuel ; le corps physique et son collider ne sont ni déplacés ni redimensionnés par un effet cosmétique. Les retours de blocage utilisent également le vecteur de sortie monde complet.

### Faces visibles et contenu solvable

La face de la flèche doit être extérieure au cube, selon la validation ci-dessus. Elle peut être occultée dans une vue donnée par un autre cube ou par le profil du plateau ; la caméra sert alors à exposer cette face. Les cubes sans ligne de vue ne sont ni verrouillés ni grisés et ne peuvent pas être sélectionnés à travers un autre cube : le raycast 3D normal renvoie le premier collider de cube rencontré.

Une direction exposée ne garantit pas qu'un niveau soit solvable. Chaque niveau Multi-face doit donc passer les deux contrôles distincts :

1. validation locale de chaque flèche et de sa face exposée ;
2. simulation complète du résolveur jusqu'à zéro cube.

Le générateur de campagne n'est pas touché. Les niveaux de démonstration sont écrits à la main et restent dans le catalogue Multi-face dédié. L'auteur choisit explicitement une face exposée pour chaque flèche, puis le test du résolveur vérifie leur solution. Aucune assignation automatique en fonction de la caméra n'est permise.

## c) Caméra et axes écran/monde

Remplacer les limites d'inclinaison par une orbite amortie à orientation quaternion autour du pivot du plateau. Le contrôleur applique le lacet autour de l'axe vertical monde et l'inclinaison autour du côté écran courant. Il évite le verrouillage aux pôles qu'une inclinaison bornée peut produire. Le zoom reste borné pour garder le plateau dans le champ et éviter de placer la caméra à l'intérieur des cubes.

Une rotation de la caméra ne tourne pas les cubes, ne réécrit pas `exit_dir` et ne change aucune règle. Les flèches sont enfants visuels des cubes avec une orientation fixe en espace monde. Après un quart de tour, leur projection à l'écran tourne naturellement avec la caméra : les axes de l'écran ne deviennent jamais des directions de jeu.

Le classificateur actuel garde la séparation entre tap, glissement et pincement. Un geste reconnu comme glissement continue de tourner la caméra et ne déclenche aucun tap à son relâchement.

**Aide à l'alignement proposée :** ne pas ajouter de snap dans la première version. Un snap modifierait la vue demandée après le geste et n'est pas nécessaire pour atteindre les six faces avec le trackball. Il compliquerait aussi le test des angles intermédiaires et demanderait une nouvelle préférence persistée. Une option de snap peut être évaluée séparément après un essai utilisateur ; elle nécessiterait alors un réglage avec valeur par défaut sûre.

La scène d'arrière-plan masque le sol et les éléments du tapis pendant les démonstrations afin de libérer la vue sous le plateau. Les autres éléments du décor n'ont pas de collision. Le raycast reste limité aux colliders des cubes.

## d) Spécification visuelle des flèches

- Une seule flèche d'issue apparaît sur le cube, exactement sur la face inscrite dans `arrow_face`, même si plusieurs faces sont exposées.
- La flèche et son médaillon sont construits dans le plan de cette face. La pointe suit exactement `exit_dir` en espace monde ; le médaillon ne présente ni miroir ni inversion à l'arrière.
- Les normales `+Y` et `-Y` utilisent les faces supérieure et inférieure. Les quatre normales latérales utilisent leur face respective.
- Un léger décalage normal évite le z-fighting sans toucher au corps ni au collider. Les matériaux restent opaques, non métalliques, non réfléchissants et non éclairés pour garder le contraste cohérent.
- Le mesh indique clairement la pointe et la queue ; le sens n'est pas encodé uniquement par une couleur ou une lettre. Les meshes et matériaux partagés doivent être mis en cache pour éviter une allocation par frame ou une duplication de ressource par cube.
- Les indicateurs n'ont pas de collision et n'interceptent pas les taps. Le raycast sélectionne le collider du cube le plus proche.
- Si un cube a plusieurs faces exposées, le niveau choisit celle qui sert de support à l'unique flèche. Aucune autre flèche ne s'allume selon l'angle de caméra.

Une face vue presque de profil a une surface projetée très petite, quelle que soit la qualité du mesh. L'exigence « lisible depuis tout angle qui montre la face » a donc une limite géométrique et dépend de la taille du cube à l'écran. Les captures devront mesurer la taille apparente et le taux de lecture dans les vues mobiles ; le mode ne doit pas afficher une flèche flottante qui pourrait être associée au mauvais cube.

## e) Indices, feedback et tutoriel

### Indice

Le choix du cube libre reste effectué par `PuzzleGrid`, indépendamment de l'orientation de la caméra. En mode Multi-face, le texte de l'indice nomme la direction monde (`+X`, `-Y`, etc.) et la face portant la flèche. Le retour visuel pulse le cube et son badge déjà attaché à la face ; il ne déplace pas le collider et ne change pas la direction réelle.

### Tap bloqué

Le feedback existant reste associé au cube touché et conserve son état de grille. Le message peut nommer la direction et la première cellule bloquante. Le mouvement d'aller-retour utilise le vecteur monde complet, y compris les déplacements verticaux, en s'arrêtant avant le cube obstacle. Aucun état verrouillé ou grisé n'est ajouté.

### Tutoriel

Ajouter une séquence Multi-face dédiée qui explique :

1. faire pivoter le plateau pour inspecter les six côtés ;
2. lire la flèche sur sa face, puis suivre sa pointe dans le monde ;
3. qu'un changement de vue ne change jamais le sens de sortie ;
4. que seuls les cubes visibles touchés par le rayon sont sélectionnés et qu'un chemin occupé bloque la sortie ;
5. que les flèches `+Y` et `-Y` font sortir les cubes vers le haut ou le bas.

Les gestes restent séparés : glisser pour orbiter, tap bref pour sélectionner. Le tutoriel doit être skippable et éviter d'intercepter les gestes de jeu une fois fermé.

### Décisions d'implémentation

1. Les trois démonstrations se choisissent dans un sélecteur dédié du HUD.
2. Aucun snap caméra n'est activé ; l'orbite est libre et amortie.
3. Le sol et le tapis sont masqués en mode démonstration pour libérer la vue inférieure.
4. Chaque cube montre une unique flèche attachée à la face explicitement déclarée.
5. La campagne conserve toujours le mode historique ; les démonstrations utilisent les six sorties.

## f) Plan d'implémentation et tests

Chaque étape doit être isolée, suivie immédiatement de toute la suite exigée :

```text
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/smoke_gameplay.gd
godot --headless --path . --script res://tests/test_gestures.gd
godot --headless --path . --script res://tests/test_tap_stress.gd
```

1. **Mode et validation des données** — Ajouter un mode historique par défaut, les données de face pour Multi-face et une validation conditionnelle. Tester les six normales, les quatre tangentes par normale, la perpendicularité, la face exposée et une face enterrée rejetée.
2. **Règles, animation et résolution** — Autoriser `±Y` seulement en Multi-face ; traiter les six axes dans rayons, distances de sortie, feedback bloqué et animation. Tester clear/blocked pour les six axes, l'obstacle le plus proche et l'absence de mutation avant un blocage.
3. **Non-régression historique et niveaux démo** — Figer des signatures de niveaux et des résultats de suppressions du catalogue historique avant l'édition, puis démontrer qu'ils restent identiques. Ajouter trois petits niveaux Multi-face construits à la main, chacun avec plusieurs faces fléchées, puis faire passer les trois au validateur et au résolveur.
4. **Attachement des flèches aux faces** — Orienter le mesh sur la face déclarée et sa tangente de sortie. Ajouter des tests de bases/orientations et de cohérence entre flèche, sortie du modèle et vecteur d'animation. Vérifier l'absence de collisions supplémentaires et de modification des colliders.
5. **Orbiter libre** — Remplacer l'inclinaison bornée par le trackball, préserver zoom/recentrage et les seuils tap-glissement-pincement. Ajouter des tests de parcours des pôles, d'orbite complète, de gestes ne produisant pas de tap et de projection stable des axes.
6. **Présentation et apprentissage** — Brancher le mode aux indices, au texte de blocage et au tutoriel sans changer les règles ni le raycast. Tester modal/input ownership, directions verticales et retour après fermeture.
7. **Validation visuelle et mobile** — À faire : capturer chaque démonstration depuis le dessus, le dessous et les quatre côtés, plus des vues obliques. Comparer l'identification des flèches, la sélection par rayon et le coût de rendu sur appareil. Faire vérifier sur téléphone la rotation, la lecture des faces, les taps, le son et la fréquence d'images ; ces points ne peuvent pas être certifiés par les tests headless.

Le générateur de campagne, ses cent niveaux, sa progression, son solveur existant, les sauvegardes existantes et la règle historique restent intacts. Aucune suppression de test ni affaiblissement d'assertion ne fait partie du plan.
