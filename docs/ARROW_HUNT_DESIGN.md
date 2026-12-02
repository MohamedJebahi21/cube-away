# Cube Away — conception du mode Arrow Hunt

**État :** conception approuvée avec les décisions du joueur du 2 décembre 2026. Aucun code Arrow Hunt n'a été ajouté à ce stade.

**Branche de travail :** `arrow-hunt`. Elle a été créée depuis l'état courant de `multi-face-view` afin de préserver les modifications déjà présentes dans l'espace de travail. Ces modifications existantes sont encore non validées par Git.

## Objectif et séparation avec le jeu actuel

Arrow Hunt est un nouveau jeu de puzzle dans lequel la pièce solide reste immobile et les flèches vivent sur sa surface. Une flèche est bloquée par une autre flèche active située plus loin dans son couloir, sur la même région plane. La pièce ne participe jamais à la règle de blocage.

Ce modèle est différent du mode Multi-face existant : dans celui-ci, un cube entier sort du plateau dans une direction ; dans Arrow Hunt, une flèche seule glisse sur la face et disparaît au bord. Arrow Hunt aura donc ses propres définitions, grille, générateur, solveur, vues et sélection de mode. `PuzzleGrid`, `LevelCatalog`, les cinq définitions historiques, le générateur de campagne, le solveur de campagne et les gestes existants garderont leurs règles actuelles.

## a) Modèle de données

### Modes et niveaux

Le mode par défaut reste `LEGACY` pour les niveaux de campagne. Le catalogue Arrow Hunt aura un type de données distinct et un marqueur explicite `ARROW_HUNT`; il ne convertira pas silencieusement un niveau de campagne ni un niveau Multi-face.

La campagne utilise actuellement `LevelDefinition` et `GridCube`. Le mode Arrow Hunt utilisera des ressources indépendantes, par exemple `ArrowHuntLevel`, `VoxelShapeDefinition`, `ArrowFaceRegion` et `SurfaceArrow`. Aucune lecture de caméra ou d'état visuel ne sera nécessaire pour résoudre un niveau.

### Forme voxélisée

La forme est une seule composante connexe d'occupation de cellules entières :

```text
VoxelShapeDefinition:
  cells: Array[Vector3i]       # cellules occupées, uniques
  bounds_min: Vector3i
  bounds_max: Vector3i
  display_name: String

ArrowHuntLevel:
  mode: ARROW_HUNT
  level_index: int
  seed: int
  shape: VoxelShapeDefinition
  face_regions: Array[ArrowFaceRegion]
  arrows: Array[SurfaceArrow]
  difficulty: ArrowHuntDifficulty

ArrowFaceRegion:
  region_id: int
  normal: Vector3i             # +X, -X, +Y, -Y, +Z ou -Z
  plane_coordinate: int
  local_u: Vector3i
  local_v: Vector3i
  cells_2d: Array[Vector2i]     # une cellule pour chaque face de voxel exposée

SurfaceArrow:
  arrow_id: int
  region_id: int
  cell_2d: Vector2i
  direction_2d: Vector2i       # +U, -U, +V ou -V uniquement
```

L'état `removed` appartient à la grille active, pas à la ressource de niveau : une table ou un bitset d'identifiants actifs évite de muter la définition réutilisable. Une flèche rendue sur une face est ainsi toujours une projection de l'état logique.

### Faces et coordonnées locales

Pour chaque cellule de forme et chaque normale cardinale, une face de voxel est exposée si la cellule voisine dans cette normale n'est pas occupée. Deux cellules exposées sont fusionnées dans la même région si elles ont la même normale, le même plan et partagent un bord. Un trou ou un espace coupe la région. Les régions planes distinctes ne sont jamais fusionnées simplement parce qu'elles ont la même normale.

Les bases tangentes sont fixes et déterministes :

| Normale | Axe local U | Axe local V |
|---|---|---|
| `+X` | `-Z` | `+Y` |
| `-X` | `+Z` | `+Y` |
| `+Y` | `+X` | `-Z` |
| `-Y` | `+X` | `+Z` |
| `+Z` | `+X` | `+Y` |
| `-Z` | `-X` | `+Y` |

Dans chaque ligne, `U × V = normale`. La direction monde d'une flèche vaut `U * direction_2d.x + V * direction_2d.y`. La caméra ne participe pas à ce calcul.

## b) Balayage, blocage et règles aux bords

Une flèche située en cellule locale `p` et dirigée selon le vecteur cardinal local `d` inspecte `p+d`, `p+2d`, etc. Elle s'arrête à la première flèche active rencontrée ou au premier pas qui sort des cellules de sa région.

- **Bloquée :** la première cellule active sur cette ligne contient une autre flèche de la même région. La tentative ne modifie pas l'état logique. La flèche visuelle avance jusqu'à toucher l'obstacle, clignote en rouge, puis retourne exactement à sa position.
- **Libre :** aucune flèche active ne se trouve dans la ligne avant la limite de la région. La grille marque la flèche comme retirée avant l'animation ; sa vue glisse hors du plan et disparaît. Une empreinte faible demeure dans sa cellule.
- **Victoire :** le dernier retrait fait passer le nombre logique de flèches restantes à zéro. Le signal de complétion part une seule fois, sans attendre les vues en animation.
- Les flèches d'une autre région ou d'une autre face ne bloquent jamais. Elles ne sont pas copiées sur la face courante par projection.
- Une cellule vide ne bloque pas. Une flèche retirée ne bloque plus.

**Bords et configurations limites :**

1. Une flèche au bord dirigée vers l'extérieur quitte avec une course nulle ou minimale.
2. Une flèche placée au bord mais dirigée parallèlement à ce bord balaie toute sa ligne intérieure jusqu'au bord opposé ; le bord ne la rend pas automatiquement libre.
3. Deux flèches en diagonale ne se bloquent pas : seules les cellules du couloir cardinal sont examinées.
4. Une ligne qui atteint un trou ou une indentation quitte la région à cet endroit. Elle ne saute pas par-dessus le vide pour toucher une face plus loin.
5. Des faces coplanaires voisines fusionnées partagent leurs cellules et peuvent donc se bloquer à travers leur ancienne couture. Des régions séparées par un vide restent indépendantes.
6. Les centres ne se superposent jamais. La géométrie du glyphe reste dans sa cellule avec une marge, même près d'une arête voxel.

**Règle par défaut retenue :** le trajet s'arrête au bord de la région plane. Une flèche sur une face adjacente ne prolonge pas le trajet. Une variante traversant les arêtes pourrait plier le trajet selon l'angle dièdre et continuer sur la face voisine ; une variante en ligne droite monde pourrait quitter puis réintégrer la surface. Ces variantes rendent le couloir, le choix du bloqueur et l'animation ambigus. Elles sont documentées mais non retenues pour la Phase 1.

## c) Génération inversée, solveur et mesures

### Génération déterministe par construction

Chaque niveau reçoit une graine locale fixe dérivée d'une graine de base et de son index. Le générateur n'utilise pas l'état global aléatoire du jeu. Le même index et la même graine produisent les mêmes cellules de forme, régions, flèches, ordre de retrait et mesures.

Le générateur procède ainsi :

1. Il construit une forme voxel connexe depuis une recette et extrait les régions planes exposées.
2. Il calcule les cellules de surface utilisables par région et établit la cible de flèches selon la taille de la surface, le niveau et le plafond global.
3. Il choisit un ordre de retrait complet `A, B, C, ... Z` avant de placer les flèches.
4. Il place les flèches en ordre inverse `Z, ... C, B, A`. Pour chaque candidate, il choisit une cellule encore libre et une des quatre directions locales. Son balayage ne doit rencontrer aucune flèche déjà placée. Celles déjà placées sont les flèches qui resteront après celle-ci dans l'ordre de jeu.
5. Il rejette une candidate qui chevauche un autre emplacement, viole la marge minimale, pointe hors d'une cellule de sa région avant le premier espace libre attendu, ou dépasse la densité définie.
6. Il valide le niveau par le solveur indépendant. Si la génération échoue après un nombre borné d'essais, elle avance vers une sous-graine déterministe, puis renvoie une erreur de recette explicite plutôt qu'un niveau non solvable.

Cette construction fournit une séquence légale connue. Les flèches ajoutées plus tard dans le placement inverse peuvent bloquer celles qui seront retirées plus tard en jeu ; elles seront retirées plus tôt et libéreront leurs couloirs. La validation du solveur ne fait pas confiance à cette justification : elle résout le niveau comme un système indépendant.

### Espacement et plafond de contenu

Le glyphe garde une empreinte inférieure à sa cellule (environ `0,72` cellule de long et `0,34` de large) avec un retrait aux bords. Le centre d'une autre flèche doit rester à au moins `0,9` cellule. Une cellule n'accepte qu'une seule flèche. Cela laisse un intervalle visuel même quand deux flèches adjacentes pointent en sens opposés.

Le plafond absolu est **240 flèches par niveau**, avec une taille maximale indicative de forme de `6 × 6 × 6` voxels. Il s'agit d'une limite technique, pas d'une cible de contenu : les niveaux 1 à 20 restent sous environ **150 flèches** jusqu'à une vérification de confort tactile sur téléphone. L'affichage regroupe les flèches statiques en instances partagées par orientation de face et direction. Seules les flèches en interaction sont transférées vers un petit groupe réutilisable de vues animées. La géométrie, les matériaux et les données de grille sont partagés ; aucun objet logique ou matériau n'est créé à chaque frame.

Le contenu est compté par **groupe de côté** (`+X`, `-X`, `+Y`, `-Y`, `+Z`, `-Z`) : viser au moins six flèches par groupe présent lorsque sa surface le permet, dix ou plus sur un grand groupe. Une petite excroissance voxel peut créer une région plane d'une seule cellule : elle peut porter de une à cinq flèches selon le motif, sans chevauchement. Cette règle par groupe de côté est approuvée.

### Solveur indépendant

`ArrowHuntSolver` reçoit seulement les régions, les flèches et l'ensemble des identifiants encore actifs. Pour une flèche, il suit les cellules locales jusqu'au bord et détecte le premier identifiant actif. Il ne reçoit ni `Camera3D`, ni raycast, ni nœud de présentation.

Il forme une vague avec toutes les flèches actuellement libres, les retire de son état temporaire, puis recommence. Une vague vide avec des flèches restantes signifie que le niveau est insoluble. Zéro flèche restante signifie qu'il est résolu. Les tests compare les blocs trouvés par le solveur à la règle de production, et vérifient les arêtes, espaces, diagonales et changements d'état.

### Difficulté

Les mesures indépendantes sont :

- nombre minimal de vagues de retraits libres en parallèle ;
- longueur de la plus longue chaîne de blocage (nombre de dépendances ordonnées) ;
- densité d'occupation des cellules de surface par région ;
- nombre de régions et de côtés portant des flèches ;
- proportion de flèches sur les faces inférieure, latérales étroites et proches d'arêtes ;
- nombre de choix libres dans les premières vagues.

La difficulté affichée combine profondeur de dépendance et variété de surfaces. La densité et l'accès aux faces servent de modificateurs, pas de substituts à la résolution. Le générateur ne règle jamais ses données à partir d'un jugement caméra.

## d) Courbe de difficulté hypothétique pour les niveaux 1 à 20

Les niveaux 1 à 3 sont de très courts tutoriels sur un cube plein de `3 × 3 × 3` voxels (et non un voxel unitaire) : chacun contient environ 8 à 12 flèches au total. Cette surface offre assez de cellules distinctes pour apprendre sans chevauchement. Ils enseignent une règle à la fois et ne cherchent pas à remplir toutes les régions de face. Cette courbe est une hypothèse de conception, pas une mesure. Après l'étape 3, imprimer les vraies vagues et chaînes pour **50 graines par recette**, puis ajuster ce tableau aux résultats. Si les chaînes mesurées sont trop courtes, le générateur ajoutera une étape déterministe de semis de chaîne avant de remplir le reste.

| Niveaux | Forme et apprentissage | Flèches indicatives | Dépendance hypothétique avant mesure |
|---|---|---:|---:|
| 1–3 | Cube plein de `3 × 3 × 3` voxels ; tutoriels sur sortie libre, blocage, empreinte et retrait | 8–12 chacun | 1–2 vagues, chaînes de 1–2 |
| 4–5 | L puis escalier ; lignes locales et plusieurs régions visibles | 16–35 | 2–4 vagues, chaînes de 2–3 |
| 6–8 | Croix et pont ; régions fusionnées, trous et bord d'une face | 36–65 | 3–5 vagues, chaînes de 3–4 |
| 9–12 | Tours reliées et variantes asymétriques ; faces latérales et dessous | 66–95 | 4–7 vagues, chaînes de 4–6 |
| 13–16 | Plus de densité et de choix ; ordre de retrait moins évident | 96–125 | 6–9 vagues, chaînes de 6–8 |
| 17–20 | Six formes voxel et densité supérieure, toujours sous le seuil de téléphone | 126–149 | 8–12 vagues, chaînes de 8–11 |

Un jeu séparé de **cinq niveaux de validation à graines fixes** couvre cinq formes différentes et sert à vérifier la génération inversée, le solveur et les métriques. Ces fixtures de validation sont distinctes des niveaux tutoriels 1–3, qui restent des cubes simples. Une forme ne peut pas atteindre sa cible si ses régions ne contiennent pas assez de cellules compatibles avec les marges. Le générateur réduit alors la cible selon une règle fixe ou choisit la recette suivante ; il ne compacte pas les flèches jusqu'à ce qu'elles se touchent.

## e) Caméra, sol et axes écran/monde

### Hauteur, cadrage et plancher

Le mode Arrow Hunt reçoit un pivot de caméra et une racine de forme distincts de la campagne. La forme est centrée autour de son pivot local puis élevée à une hauteur monde d'environ `+5,5` unités ; avec une hauteur maximale de six voxels, son bas reste nettement au-dessus du plancher salon existant à `Y = -3,65`. Le pivot de caméra suit ce centre élevé. Le cadrage de sphère englobante existant fournit une distance qui inclut toutes les orientations ; la taille de forme et le zoom maximum sont bornés pour que la silhouette reste visible au zoom le plus éloigné comme au plus proche.

**Comportement choisi : trackball quaternion**, sans limite de tangage et sans maintien artificiel du haut écran sur `+Y`. L'orientation suit continûment le geste, même au passage par les pôles et en vue dessous ; l'écran peut donc rouler avec le trackball. Les flèches et leurs vecteurs monde restent fixes. Une vue caméra arbitraire n'a pas une table constante « haut écran = +Y » : les directions écran sont calculées en projetant les axes monde dans la base caméra. Les tests traverseront les pôles dans les deux sens et vérifieront continuité quaternion, bases de projection finies, et absence de changement des flèches monde. Arrow Hunt ne remplace ni ne retune les limites de zoom utilisées par les niveaux de campagne.

Le sol actuel est un volume opaque, donc rendre seulement ses faces avant ne résout pas la vue depuis dessous. La solution retenue est un test de hauteur du centre caméra par rapport à `FLOOR_Y`, uniquement en Arrow Hunt : cacher le décor salon complet (sol, tapis, meubles et murs) quand la caméra descend sous le plancher et le restaurer quand elle remonte. Pour éviter tout scintillement, appliquer une hystérésis : cacher sous `FLOOR_Y - 0,15`, restaurer au-dessus de `FLOOR_Y + 0,15`, et utiliser une transition d'opacité très courte de `0,12 s`. Le ciel reste visible. Cela ne demande pas de shader par pixel. L'activation du décor reste inchangée en campagne et dans le mode Multi-face.

### Projection après rotation et franchissement des pôles

Le trackball autorise le roulis : après avoir traversé un pôle, le haut écran peut être une direction monde différente de `+Y`. Le mapping canonique des faces cardinales n'est donc qu'un repère de test pour quatre vues sans roulis, et ne définit jamais le comportement global :

| Caméra depuis | Droite écran | Haut écran |
|---|---|---|
| `+Z` | `+X` | `+Y` |
| `+X` | `-Z` | `+Y` |
| `-Z` | `-X` | `+Y` |
| `-X` | `+Z` | `+Y` |

Les flèches restent fixes : une rotation de caméra transforme uniquement leur projection. Pour toute orientation quaternion `q`, le vecteur droite écran est `q * +X` et le vecteur haut écran est `q * +Y`; les directions de surface sont projetées sur ces axes pour l'aide visuelle, jamais pour réécrire les règles. Tests dédiés couvrent les quatre vues cardinales, les pôles exacts, le passage au-dessus et au-dessous de chaque pôle, puis une rotation oblique après traversée.

## f) Spécification visuelle et interaction

### Forme unique et flèches

- La pièce entière utilise une seule couleur mate et opaque. Aucune palette par voxel, face ou région n'est exposée en Arrow Hunt.
- La géométrie du corps est construite depuis l'union de voxels occupés, en ne gardant que les faces extérieures et en fusionnant les rectangles coplanaires. Les coutures internes entre cubes ne sont pas dessinées.
- Un léger chanfrein **plan** sur les arêtes et un éclairage doux donnent une profondeur lisible sans créer de surfaces arrondies. Une seule ressource de matériau uniforme est partagée.
- Le glyphe est une flèche plate, avec pointe et queue asymétriques, fixée dans le plan monde de la région. Un matériau partagé non éclairé garde un contraste constant sur les côtés et dessous. Une mince bordure de contraste distingue le glyphe du corps uniforme ; ni reflet ni transparence ne porte le sens.
- Aucun glyphe n'est orienté vers la caméra et aucun dos de flèche ne redéfinit la direction.
- Le plafond de contenu est 240 flèches. Les flèches inactives sont des instances regroupées par face/direction ; les quelques flèches en animation utilisent des éléments préalloués.

### Empreintes, blocage et sortie

- Chaque retrait laisse une empreinte mate à faible contraste (contour creux de la cellule, sans pointe). Elle différencie une cellule vidée d'une cellule qui n'a jamais reçu de flèche.
- Le retrait logique est commité avant l'animation. L'empreinte reste attachée au corps immobile.
- Le blocage reprend précisément le langage actuel de Cube Away : courte glissade jusqu'au contact, flash rouge, pause brève, retour amorti. Le son de blocage et l'haptique sont ceux du mode cube. Seule la vue de flèche bouge ; aucun collider du corps n'est déplacé ou redimensionné.
- Une flèche libre glisse sur son plan, franchit le bord, puis disparaît. Le reste de la pièce ne change pas.

### Sélection et cible tactile

Un rayon part du point de tap et touche la surface visible de la pièce. La face du résultat identifie une région et les coordonnées locales `u,v`. Les flèches cachées par la pièce ne sont jamais candidates. Dans la région touchée, la logique choisit l'ancre la plus proche du point du rayon si elle tombe dans une cible agrandie d'environ `1,3×` autour du dessin. En cas d'égalité, le plus petit identifiant stable gagne. Un rayon sans flèche dans la cible (surface nue, empreinte ou espace) ne fait rien.

Le glyphe fait environ `0,72` cellule en longueur. Le cadrage par défaut vise au moins **24 px de longueur de flèche** et une cible d'au moins **44 dp** dans le profil portrait de référence. Ces seuils doivent être calculés sur la projection caméra pour les six faces et confirmés avec le test de taille d'écran ; si une forme ne peut pas atteindre ces minima, sa taille ou son cadrage doit être réduit avant d'ajouter des flèches.

Les colliders servent à identifier la première surface visible. Il n'existe pas de collider par flèche. La proposition est un collider statique unique à surface concave construit depuis l'enveloppe voxel fusionnée ; son plan de collision est limité à la sélection Arrow Hunt. La normale de contact et le point monde déterminent la face locale. La forme reste fixe pendant toutes les animations.

### Compteur, indices et victoire

- Un petit HUD Arrow Hunt séparé affiche `flèches restantes / total`, et facultativement les comptes des six côtés. `hud.gd` ne sera pas réécrit ; l'interface ajoutée sera un composant dédié branché sur les signaux d'état.
- L'indice choisit toujours une flèche actuellement libre au moyen du solveur. Il tourne d'abord la caméra pour présenter sa face, attend la transition, puis pulse cette flèche. Il ne retire et ne déplace aucune donnée de règle.
- Le classificateur de geste existant reste la source de vérité : glisser orbite, tap bref sélectionne, deux doigts pincent. Une orbite ne produit jamais de tap à sa fin.
- Une tentative bloquée ne coûte rien et ne marque pas l'arrow comme consommée.
- La dernière flèche retire son état logique et appelle le flux de complétion existant une seule fois, puis `Suivant` charge le prochain niveau Arrow Hunt.

## g) Phase 2 — faces planes inclinées (conception seulement)

Un solide à faces inclinées ne peut plus être représenté comme un simple tableau de cellules `Vector2i` dans les axes monde. Chaque polygone plan reçoit un repère tangent orthonormé `(u,v,n)`, une origine et un contour 2D mesuré dans ce repère. L'ancre d'une flèche est une position 2D, sa direction un vecteur 2D unitaire autorisé dans le plan, et son glyphe est transformé dans le monde par la base `(u,v,n)`.

Le balayage devient une opération géométrique 2D : intersecter le rayon ou le couloir balayé par l'empreinte de flèche avec le contour polygonal, trouver le premier point de sortie du domaine et le premier disque/rectangle d'empreinte d'une flèche encore active sur la même face. Une grille UV discrétisée reste possible pour générer et espacer des flèches, mais la vérification finale doit utiliser la géométrie du polygone pour éviter qu'une cellule partiellement extérieure ne produise un trajet illégal. Le solveur reste déterministe et sans caméra.

Risques : choix d'une paramétrisation et des axes locaux pour des triangles, densité inégale des cellules UV, arrondis le long des limites, faces très petites qui ne peuvent pas porter de flèche lisible, trous et polygones concaves, intersections de la sélection avec des normales similaires, et changements de repère à une arête. Faire suivre une flèche au-delà d'un bord demande un transport de direction autour de l'angle dièdre et un choix explicite de surface suivante. Les triangles de collision et le solveur doivent tous deux utiliser la même face et le même contour. Les prismes triangulaires, pyramides et gemmes facettées restent hors Phase 1.

## h) Décisions approuvées

1. Le contenu est compté par côté : six flèches lorsque la surface le permet, 1 à 5 sur les petites régions et 10 ou plus sur les grands côtés.
2. 240 est le plafond technique absolu. Les niveaux 1 à 20 restent sous environ 150 flèches jusqu'au test tactile sur téléphone.
3. La progression Arrow Hunt utilise `arrow_hunt_unlocked_level`, valeur sûre par défaut `0`, isolée des valeurs de campagne.
4. L'indice tourne vers une flèche qui est libre au moment du choix, puis la met en évidence ; il ne la retire jamais.
5. Le décor se masque sous le plancher uniquement pour Arrow Hunt, avec hystérésis `-0,15/+0,15` unité et fade `0,12 s` pour éviter le scintillement.
6. L'orbite Arrow Hunt utilise un trackball quaternion continu avec roulis permis au passage des pôles.
7. L'échantillonnage des métriques après l'étape 3 utilise 50 graines par recette ; le tableau de difficulté sera ajusté aux mesures, et une étape de semis de chaîne sera ajoutée si les dépendances sont trop courtes.
8. Les niveaux tutoriels 1–3 sont des cubes simples de 8–12 flèches. Cinq fixtures de validation distinctes couvrent cinq formes.
9. Après la logique de l'étape 2, livrer un prototype visuel brut (forme plate, flèches simples, tap, rebond bloqué, retrait) pour essai téléphone avant de construire le rendu final.
10. Le retour audio/visuel de retrait réutilise `RemovalEffectPool` et `RemovalComboTracker`.
11. L'étape de sélection compare la cible issue du point de face UV à une recherche de la flèche la plus proche en espace écran, notamment sur faces très inclinées ; garder la méthode donnant les meilleurs tests sans sélectionner une face cachée.
12. Le travail Git actuellement présent doit être groupé en commits clairs avant l'étape 1.

## i) Plan d'implémentation et tests

Chaque étape se termine par les quatre suites complètes. Une défaillance causée par un changement est corrigée sans supprimer ni affaiblir le test.

1. **Types et logique de surface Arrow Hunt** — Ajouter les types indépendants, validation de formes voxélisées, extraction et fusion de régions coplanaires, coordonnées locales et fonctions pures de topologie/transformations sans retrait d'état. Tests : cellules uniques, connexité, six normales, bases tangentes, faces exposées, régions coplanaires reliées, trous et indentation. Exécuter les quatre suites obligatoires.
2. **Règles et solveur** — Ajouter le sweep par région, le blocage premier obstacle, le retrait atomique et le solveur par vagues. Tester bord, ligne parallèle, diagonale, trou, régions séparées, empreinte d'état, victoire une fois et absence de lecture caméra. Exécuter les quatre suites.
3. **Génération et données de validation** — Ajouter six recettes de formes, génération inversée, graines déterministes et métriques. Créer les niveaux 1–3 tutoriels cubiques (8–12 flèches), les niveaux de progression restants et cinq fixtures de validation sur cinq formes. Tester 50 graines par recette, imprimer vagues/chaînes réelles, ajuster ce tableau et ajouter un semis de chaînes si nécessaire. Exécuter les quatre suites.
4. **Prototype jouable pour téléphone — avant le rendu final** — Ajouter la pièce en aplats, flèches simples, sélection, retour bloqué et retrait libre ; partager seulement les cues nécessaires, sans construire le mesh fusionné ni les MultiMesh définitifs. Vérifier l'export Android et faire essayer le ressenti tactile avant l'étape 5.
5. **Rendu uniforme et sélection finale** — Construire le mesh d'enveloppe sans coutures, flèches groupées, empreintes, cibles élargies et choix de picking. Comparer et tester les méthodes face-UV et plus proche écran, surtout sur les faces foreshortened, sans rendre sélectionnables les faces masquées. Exécuter les quatre suites.
6. **Retours, mode et UX** — Réutiliser l'effet de retrait et le tracker de combo actuels ; construire la réserve d'animation, le compteur et l'indice garanti libre. Brancher la progression avec `arrow_hunt_unlocked_level` par défaut `0`, la victoire et la suite de niveaux dans les scènes Arrow Hunt dédiées.
7. **Caméra, décor, cadrage et audit** — Ajouter le trackball de mode, les tests de traversée des pôles, le cadrage sphérique et le seuil du décor avec hystérésis/fade. Vérifier que la campagne et Multi-face sont inchangés, comparer les 100 signatures, exécuter les quatre suites et exporter l'APK. L'essai téléphone mesure confort du pouce, lisibilité, orbite, sol et FPS.

Suites obligatoires à chaque étape :

```text
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/smoke_gameplay.gd
godot --headless --path . --script res://tests/test_gestures.gd
godot --headless --path . --script res://tests/test_tap_stress.gd
```

**Étape suivante approuvée :** implémenter uniquement l'étape 1, puis exécuter et rapporter les quatre suites avant de continuer.
