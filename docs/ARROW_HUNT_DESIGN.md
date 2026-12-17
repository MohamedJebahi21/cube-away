# Exit Vector — Arrow Hunt Design Specification (3D Shape with Arrows)

**Branche de travail :** `arrow-hunt` (créée à partir de `master` / commit le plus récent).
**Specification and code comment language:** English.
**Conventions de nommage de code :** `snake_case` pour fonctions et variables, `PascalCase` pour classes et types.

> **Note de statut (2026-12-03) :** Ce document est une spécification de conception historique, pas une description garantie de la version actuelle. Le code source actuel et [le guide d’architecture](AI_TOOL_GUIDE.md) font autorité pour l’implémentation. En particulier, les objectifs de 60 FPS, d’allocation nulle par frame et les limites de flèches ci-dessous sont des objectifs de conception, pas des résultats mesurés. Le mode livré dans le code utilise `ArrowHuntMode`, un générateur déterministe de 36 niveaux, `ArrowHuntGrid` et `ArrowHuntRenderer`.

> **Source implementation update (2026-12-03):** The first three cube levels target 36, 42, and 48 arrows, with at least six arrows on each cardinal face of the tutorial cube. The voxel body is one continuous, single-color mesh with no per-cell seams. Arrow paths use a shared bold zigzag mesh. Free arrows slide out in blue and fade; blocked arrows bump back and stay red. The campaign uses the same blue sky, white blocks, dark arrows, blue exit animation, and arcade-blue interface. These changes still need a runtime check.

> **Source implementation update (2026-12-06):** `SurfaceArrow` now supports standard, wrap, and double-ended types. `ArrowHuntGrid` resolves wrap transitions onto adjacent exposed face cells and checks both directions for double-ended arrows, preferring the primary direction when both are clear. `ArrowHuntGenerator` introduces these around levels 40 and 80 and solver-checks the first 300 levels in the current full-suite run. Distinct curl-tail/two-head meshes and one-time explanations are in source; visual feel and edge readability still need Android playtesting.

> **Source implementation update (2026-12-06, phone-count pass):** Generated levels now target 8–20 arrows on levels 1–5, 20–45 on 6–15, 40–75 on 16–30, 70–110 on 31–36, then grow by about one arrow every six levels to a hard cap of 120. Counts are still bounded by exposed-surface capacity and levels remain solver-verified. The projected 44 dp tile-size requirement is handled in a separate camera/framing pass.

> **Source implementation update (2026-12-06, tile-size pass):** The shared portrait framing helper measures the smallest camera-facing tile edge against a 96 px floor at 720×1280. Voxel recipes step down in size and faceted recipes coarsen their face-cell spacing until that edge clears the floor. The requested count curve remains the target; generation lowers actual counts only when the larger face cells leave less surface capacity. Every level remains validated and solver-checked. Capture diagnostics report the projected edge at all three reference sizes for levels 1–300.

> **Line-arrow migration (2026-12-07):** The `LineArrow` data type is now defined as an ordered tail-to-head list of 2–9 orthogonal cells on one face region. Validation rejects repeated cells, diagonal steps, and cells outside the face. `SurfaceArrow` and the existing runtime remain temporarily available while the rules, generator, renderer, and save compatibility move to the new model in subsequent commits.

> **Rules migration (2026-12-07):** `ArrowHuntGrid` now indexes every body cell of each line and checks the straight exit ray from its head. Blocked attempts leave the logical state unchanged. `LineArrow.snake_positions_at()` supplies a deterministic tail-to-head polyline for continuous view animation; the old `SurfaceArrow` sweep remains available for compatibility.

> **Generator migration (2026-12-07):** Arrow Hunt now builds seeded self-avoiding line paths and records a reverse removal order. The solver uses line occupancy; `SurfaceArrow` head adapters exist only for the renderer during this migration. This update supersedes the historical non-cube level recipes below for generated campaign, daily, and endless play.

> **Cube level bands (2026-12-07):** Generated campaign, daily, and endless content now uses cubes only. Face grids are 4×4 at levels 1–5, 5×5–6×6 at 6–15, 6×6–8×8 at 16–30, then 8×8 through 10×10 with a hard 10-cell side cap. Seeded paired-row or paired-column paths cover each rectangular cube face and are placed in a clear reverse order. Faceted geometry tools remain in source for future work, but are not selected by generated play.

> **Line rendering pass (2026-12-07):** `ArrowHuntRenderer` now draws each path as a face-aligned mesh with a 0.30-cell stroke, rounded bends, square tail, and 0.90×0.55-cell triangular head. The head tip sits 0.10 cell inside the head cell's outer edge. Default lines use `#1F1F24`; the body is an opaque white rounded cube with a 0.055-cell bevel; Arrow Hunt uses the `#DCEBF8` background and stable white-top/`#E9EDF2`-side colors for consistent contrast. The 39 desktop captures were refreshed at all three reference sizes and visually inspected; they are not Android-device evidence.

> **Turn radius polish (2026-12-08):** The line mesh joins turns with a 0.12-cell corner radius while preserving the 0.30-cell stroke. This is a geometry-only presentation change.

> **Opaque cube material pass (2026-12-07):** Arrow Hunt's cube material explicitly uses `#FFFFFF`, roughness 0.90, disabled transparency, and zero instance transparency. Vertex colors keep the top face white and side faces near `#E9EDF2` against the pale-blue sky; ambient, key, and fill colors remain neutral white for other lit scene geometry. There is no ghost-through geometry or material pass. Automated checks verify material and face-color data; rendered face-color targets are reviewed with the final captures.

> **Camera fit pass (2026-12-08):** The reset/default view projects all eight cube bounds corners and fits their screen-space silhouette to 88% of the 0.93-safe play-area width. It centers that silhouette between the HUD and bottom actions, respects `KEEP_WIDTH` on portrait viewports, and uses the same framing after reset and level load. The capture harness reports projected silhouette width and vertical center at all three reference sizes, alongside the existing level-1 cell-size diagnostic.

> **Face seam inset pass (2026-12-07):** Static line geometry is clamped to a 0.12-cell inset from each face's rectangular bounds so strokes and heads cannot cross cube seams. The transient snake-flight mesh keeps its full travel range for the exit animation. Geometry tests cover all four face edges and the renderer's static mesh path.

> **Line movement and feedback pass (2026-12-07):** A clear tap moves the whole path as a snake along the head's exit ray at about 14 cells per second, then fades it as the tail leaves the face. A blocked line advances to its blocker, turns `#E5484D`, returns over 0.25 seconds, and stays red for 0.4 seconds. The existing light clear and heavier blocked haptics are retained. Grid state remains authoritative; tests cover fractional movement along a bend and rebuilding the moving mesh. Physical Android performance and haptic feel are not verified.

> **Line body picking pass (2026-12-07):** Each active `LineArrow` has one ray-pick area containing one enlarged collision box per path cell, all mapped to that line ID. The ray query considers line areas from nearest to farthest and stops at the visible cube surface, so a line on a hidden face cannot be selected through the cube. A pure helper test checks nearest-hit selection and deterministic ties; a renderer test checks that each path cell receives a box. Physical touch-size and device validation remain open.

> **HUD and line hint pass (2026-12-07):** Challenge displays remaining moves as `↑ N`. Accessible descriptions say the corresponding count explicitly. Hint now pulses a gold overlay built from the complete free line mesh, rotates that face toward the player, and clears the overlay after three pulses. Reduced motion holds the overlay briefly without pulsing. No scoring, rules, or saves changed in this pass.

> **Zen removed (2026-12-10):** Zen mode no longer exists. Every Arrow Hunt run uses the three mistake stars; after the third blocked tap the only options are Retry and Home. Old saves keep their earned stars; the Zen preference and Zen-only result keys are dropped on load.

> **Challenge mistake-star loss and reward pass (2026-12-08):** Challenge starts with three mistake stars. Each blocked line tap removes one star, and the third blocked tap opens the failure card after the bounce animation. A completed Challenge level awards the mistake stars left: 3 stars with no blocked taps, 2 after one, and 1 after two. An assisted clear awards 0. There is no move budget. Blocked taps are derived from the existing move count and removed-line IDs, so the save schema is unchanged; a resumed run with three blocked taps reopens the failure card.

> **Active-run version pass (2026-12-07):** Arrow Hunt run snapshots now store `run_version = 2`. Missing or older versions are discarded before attempting to restore removed IDs; saved stars, level unlocks, and progress schema version 1 are untouched. New snapshots continue to store the same level, removed IDs, move count, mode, and daily date fields.

> **Line-arrow regression pass (2026-12-07):** The full suite validates and solver-checks 300 seeded levels in each of four progression bands (1,200 samples total). The line-picking regression verifies that every body-cell hit box matches its path cell and touch-box dimensions.

> **Arrowhead size pass (2026-12-07):** Static line meshes keep a 0.30-cell stroke and use a 0.90×0.55-cell triangular head, with the tip 0.10 cell inside the head cell's edge. The capture harness checks every head on levels 1, 12, 27, and 36 against the 3× projected screen-width minimum at 720×1280.

> **Path variety pass (2026-12-07):** Seeded reverse-order generation targets a 40/40/20 short/medium/long length mix, 0–3 turns, no tight U-turns, and no more than two parallel legs in one path. Exit directions are balanced per face, and every placement keeps its head ray clear of lines placed earlier.

> **Spiral rejection pass (2026-12-07):** Generator validation rejects paths with three consecutive same-direction turns and paths whose head falls inside the axis-aligned bounds of their earlier cells. Two same-direction turns remain valid when the head finishes outside those bounds. Existing length, direction-balance, and solver-distribution checks remain in `tests/test_arrow_hunt_generation.gd`.

> **Coverage fill pass (2026-12-07):** Random growth targets 90% face occupancy, then tries short 2–3 cell lines for gaps. If that stalls below the required coverage, a deterministic tiling fallback fills rectangular cube faces with straight rows and valid bent macros; a dependency sort keeps the reverse-ID solution clear. Fallback paths pass the same shape checks as random growth. From level 6 on, generation regression checks every face across 300 seeds per level band and requires at least 95% occupied cells; smaller tutorial faces may remain sparser. The full Godot suite verifies solver and reverse-order replay behavior.

> **Capture refresh (2026-12-07):** The desktop harness regenerated 39 full-screen captures at 720×1280, 1080×2400, and 1440×3200, plus 720×720 board crops for levels 1, 12, 27, and 36. The missing `docs/design/reference/cubeaway-frames.png` was added as a reference study based on the requested white cube, black lines, and pale-blue background. The capture README places each board crop beside that study. These remain desktop visual artifacts, not Android-device evidence.

> **Reference note (2026-12-17):** The reference recording is another game's footage and is deliberately not committed to this public repository; visual comparison was done by review.

> **Reference asset correction (2026-12-08):** The generated study was removed because it was not the supplied reference. The real `docs/design/reference/cubeaway-frames.png` is still pending; until it is provided, the capture README lists the four board crops with a pending-reference marker rather than presenting an invented comparison.

> **Capture refresh (2026-12-08):** The windowed harness regenerated 39 full-screen screenshots at 720×1280, 1080×2400, and 1440×3200, plus square board crops for levels 1, 12, 27, and 36. It reports an eight-corner silhouette width of 88.0% of the safe play area and vertical center of 0.512 at every checked size. The harness exited successfully with SubViewport resize and renderer/text shutdown leak diagnostics; these are desktop artifacts, not Android-device evidence.

---

## Vue d'ensemble et Objectif

Le mode **Arrow Hunt** transforme l'expérience de puzzle 3D en proposant un solide tridimensionnel plein, d'une **teinte unique et uniforme** (aucun code couleur par cube ni par face), sur les faces extérieures duquel sont disposées des flèches planes.
Le joueur orbite librement à 360° autour de l'objet (y compris vue plongeante zénithale et vue sous la base) et touche les flèches pour les faire glisser et les évacuer de la forme.
Le jeu s'inspire du genre populaire des puzzles 3D de flèches, mais utilise des visuels, graphismes, sons, retours haptiques et une interface **100 % originaux**, sans copier d'assets ni de marque existants.

### Contraintes Fondamentales (Non-Négociables)
1. **Intégrité absolue du mode Campagne existant** : Les 100 niveaux historiques, leur générateur procédural, leur solveur et le système de sauvegarde restent **100 % intacts et non modifiés**. Le nouveau mode est un choix explicite via un drapeau de niveau (`ARROW_HUNT`) et un écran/sélecteur dédié.
2. **Règles dans la logique, jamais dans le visuel** : Le moteur de règles (`ArrowHuntGrid`, `ArrowHuntSolver`) est en GDScript pur et n'accède **jamais** à l'état de la caméra, aux nœuds de scène ou aux raycasts.
3. **Génération résoluble par construction** : Les niveaux sont générés à rebours (du dernier coup au premier), garantissant mathématiquement l'absence de cycle ou de blocage mutuel et assurant au moins une solution complète valide.
4. **Performance mobile (Android bas/moyen de gamme)** : Rendu fluide à 60 FPS, zéro allocation par frame (`zero allocation per frame`), instanciation groupée (`MultiMesh`) pour les flèches statiques, matériau unique partagé pour le solide 3D, et plafond maximal de 240 flèches par niveau (les 20 premiers niveaux restant sous 150 flèches).

---

## a) Modèle de Données

### 1. Séparation des Modes et Rétrocompatibilité
La campagne historique repose sur `LevelDefinition`, `GridCube` et `PuzzleGrid`.
Le mode Arrow Hunt introduit ses propres structures de données totalement indépendantes :
- `ArrowHuntShape` (définition de la géométrie du solide voxel)
- `ArrowFaceRegion` (région plane coplanaire sur une face du solide)
- `SurfaceArrow` (donnée immuable d'une flèche sur sa face)
- `LineArrow` (chemin ordonné de cellules, queue vers tête, sur une seule face)
- `ArrowHuntLevel` (ressource de niveau complète)
- `ArrowHuntGrid` (état logique dynamique en cours de partie)

Les niveaux historiques conservent leur énumération par défaut `GameMode.LEGACY`, tandis que le nouveau mode porte `GameMode.ARROW_HUNT`.

### 2. Définition de la Forme Voxel (Phase 1)
En Phase 1, toutes les formes sont construites par agrégation de voxels unitaires sur une grille 3D discrète entière :
```text
ArrowHuntShape:
  cells: Array[Vector3i]         # Liste des coordonnées discrètes des voxels occupés
  bounds_min: Vector3i           # Boîte englobante minimale (AABB)
  bounds_max: Vector3i           # Boîte englobante maximale (AABB)
  dimensions: Vector3i           # bounds_max - bounds_min + (1, 1, 1)
  center_offset: Vector3         # Décalage pour centrer le solide au point d'origine (0, 0, 0)
```

**Contraintes de validité topologique de la forme :**
- **Connexité stricte 6-voisins** : L'ensemble des voxels doit former un seul bloc connexe partageant des faces entières (aucun îlot disjoint relié uniquement par une arête ou un sommet).
- **Unicité des cellules** : Aucune cellule en double dans `cells`.
- **Dimensions bornées** : Forme contenue dans un volume maximal de `6 × 6 × 6` voxels.

**Les 6 formes de la Phase 1 :**
1. **Cube plein** (`cube`) : `3 × 3 × 3` voxels.
2. **Coude en L** (`elbow`) : Deux barres orthogonales reliées.
3. **Escalier** (`staircase`) : Marches étagées régulières avec faces verticales et horizontales multiples.
4. **Croix 3D / Bloc en plus** (`cross`) : Noyau central avec 6 excroissances orthogonales.
5. **Pont / Arche** (`bridge`) : Deux piliers verticaux reliés par une travée supérieure, créant un tunnel/passage intérieur.
6. **Tours jumelles** (`towers`) : Deux colonnes surélevées reliées par une base commune étroite.

### 3. Extraction des Faces et Régions Coplanaires (`ArrowFaceRegion`)
Pour chaque cellule voxel occupée `c` et pour chacune des 6 normales cardinales `n ∈ {+X, -X, +Y, -Y, +Z, -Z}` :
- Si la cellule voisine `c + n` est **vide**, cette face unitaire de voxel est **exposée**.
- Les faces de voxels exposées qui ont la même normale et sont situées dans le même plan (même coordonnée axiale selon `n`) et qui sont adjacentes 4-connexes sont **fusionnées en une seule région plane coplanaire** (`ArrowFaceRegion`).
- Si deux surfaces coplanaires de même normale sont séparées par un vide (par exemple les sommets de deux tours distinctes), elles constituent **deux régions distinctes**.

**Repères locaux 2D orthonormés directs (`u × v = n`) :**
Chaque région possède une base locale directe canonique permettant d'exprimer les cellules 2D :

| Normale monde `n` | Axe local U | Axe local V | Plan de coordonnées |
|---|---|---|---|
| `+X` `( 1,  0,  0)` | `-Z` `( 0,  0, -1)` | `+Y` `( 0,  1,  0)` | `X = coord` |
| `-X` `(-1,  0,  0)` | `+Z` `( 0,  0,  1)` | `+Y` `( 0,  1,  0)` | `X = coord` |
| `+Y` `( 0,  1,  0)` | `+X` `( 1,  0,  0)` | `-Z` `( 0,  0, -1)` | `Y = coord` |
| `-Y` `( 0, -1,  0)` | `+X` `( 1,  0,  0)` | `+Z` `( 0,  0,  1)` | `Y = coord` |
| `+Z` `( 0,  0,  1)` | `+X` `( 1,  0,  0)` | `+Y` `( 0,  1,  0)` | `Z = coord` |
| `-Z` `( 0,  0, -1)` | `-X` `(-1,  0,  0)` | `+Y` `( 0,  1,  0)` | `Z = coord` |

Chaque région conserve :
- `region_id: int`
- `normal: Vector3i`
- `local_u: Vector3i`, `local_v: Vector3i`
- `plane_coordinate: int`
- `cells_2d: Array[Vector2i]` (ensemble des cellules occupées par la région dans le repère local U, V)
- `aabb_2d: Rect2i` (boîte englobante locale)

### 4. Flèches de Surface (`SurfaceArrow`) et État Logique
```text
SurfaceArrow:
  arrow_id: int                # Identifiant entier unique (0 .. N-1)
  region_id: int               # Référence à la région de face
  cell_2d: Vector2i            # Emplacement (u, v) dans la grille locale de la région
  direction_2d: Vector2i       # Direction locale cardinale: (1,0), (-1,0), (0,1) ou (0,-1)
```

**Direction monde :** `direction_monde = local_u * direction_2d.x + local_v * direction_2d.y`.
Elle est invariante et fixée dans l'espace monde. La caméra ne modifie jamais ce vecteur.

**Séparation État / Définition :**
L'état d'avancement (flèches retirées vs actives) est stocké exclusivement dans `ArrowHuntGrid` :
- `active_arrow_ids: Dictionary` (ou ensemble d'identifiants actifs `arrow_id -> SurfaceArrow`)
- `region_occupancy: Dictionary` : `(region_id, cell_2d) -> arrow_id`
- `removed_arrows_count: int`
- `remaining_arrows_count: int`

---

## b) Balayage, Blocage et Règles aux Bords

### 1. Algorithme de Balayage sur la Région Plane
Lorsqu'une flèche `A` située à la cellule locale `p = cell_2d` et orientée vers `d = direction_2d` est sollicitée :
1. On avance pas à pas le long de la ligne discrète : `pos = p + k * d` pour `k = 1, 2, 3, ...`
2. Pour chaque position `pos` :
   - **Cas A : Présence d'une flèche active** (`region_occupancy.has((region_id, pos))`) :
     La flèche `A` est **BLOQUÉE**. L'obstacle rencontré est identifié par cet `arrow_id`. Le balayage s'arrête immédiatement.
   - **Cas B : Sortie du domaine de la région** (`not region.contains_cell(pos)`) :
     La flèche `A` a atteint le bord de la surface sans rencontrer d'obstacle. La flèche est **LIBRE**. Le balayage s'arrête avec succès.
   - **Cas C : Cellule vide appartenant à la région** :
     Le balayage continue à l'étape `k + 1`.

### 2. Comportement et Retours Visuels / Haptiques
- **État BLOQUÉ** :
  - **État logique** : Strictement inchangé. Aucune pénalité, aucun point retiré, aucun coût.
  - **Animation** : La flèche avance le long de sa direction jusqu'à toucher l'obstacle (distance de contact de sécurité d'environ `0.3` cellule), clignote en rouge d'alerte, marque une micro-pause (`0.08 s`), puis revient de manière élastique amortie à sa position initiale.
  - **Absence de dérive (Zero Drift)** : La position de repos est mise en cache ; tout tween en cours est annulé à l'impact pour garantir que la flèche revient au pixel près à sa coordonnée d'origine.
  - **Son et Haptique** : Réutilisation directe du son `thud` étouffé et du motif haptique double pulsation d’Exit Vector.
- **État LIBRE** :
  - **État logique** : La flèche est marquée comme retirée **atomiquement et immédiatement** dans `ArrowHuntGrid`. Le compteur de flèches restantes décrémente de 1.
  - **Animation** : La flèche glisse le long de sa direction, franchit l'arête de la face, et s'évanouit dans le vide (fade out + réduction d'échelle).
  - **Empreinte (Imprint)** : Une marque en creux mate et discrète apparaît à l'emplacement libéré.
  - **Son et Haptique** : Gamme pentatonique avec pitch progressif selon le combo de retraits consécutifs (`RemovalComboTracker`), micro-vibration haptique franche.
- **État VICTOIRE** :
  - Déclenché dès que `remaining_arrows_count == 0`.
  - Émission unique du signal de complétion sans attendre la fin des tweens de disparition.
  - Affichage de l'écran de victoire avec étoiles de maîtrise et bouton pour passer au niveau suivant.

### 3. Cas Limites (Edge Cases)
1. **Flèche en bordure orientée vers l'extérieur** :
   La cellule suivante `p + d` est immédiatement hors région. La flèche est libre d'emblée et quitte la face avec une course minimale.
2. **Flèche longeant une arête (direction parallèle au bord)** :
   Même si elle a du vide sur son flanc immédiat, son déplacement s'effectue le long de la ligne intérieure. Elle doit balayer toute la rangée jusqu'à l'extrémité de l'arête. Si une autre flèche se trouve sur cette ligne, elle est bloquée.
3. **Flèches diagonales adjacentes** :
   Le balayage étant strictement 1D cardinal dans la grille locale (`+U, -U, +V, -V`), deux flèches en contact par un coin (diagonale) ne sont pas sur la même ligne de balayage et ne se bloquent jamais.
4. **Régions coplanaires fusionnées** :
   Sur une face composée de plusieurs cubes voisins coplanaires (par exemple un panneau 3x2 sur un coude en L), le balayage traverse la frontière entre les voxels. Une flèche sur le voxel A bloque une flèche sur le voxel B si elles sont alignées.
5. **Trous, échancrures et indentations** :
   Si la forme présente un trou ou un retrait, la cellule `pos` correspondante ne fait pas partie de `cells_2d`. Le balayage s'arrête donc au bord du trou et la flèche est considérée comme libre (elle s'échappe dans le trou). Elle ne saute jamais par-dessus le vide pour heurter une face située plus loin.

### 4. Alternatives pour les Trajectoires Inter-Faces (Cross-Face Paths)
- **Règle par défaut (Retenue pour Phase 1)** :
  L'arête de la face constitue la sortie définitive. Les flèches sur d'autres faces ne bloquent jamais. Cette règle offre une lisibilité immédiate, évite toute ambiguïté géométrique et permet au joueur d'anticiper mentalement les coups sans devoir faire tourner la caméra pour vérifier l'arrière d'une arête.
- **Alternative A : Continuité dièdre pliée (Wrap around edge)** :
  La flèche pivote de 90° à l'arête et continue sa course sur la face adjacente.
  *Inconvénients majeurs* : Sur les coins trirectangles (sommet où 3 faces se rencontrent), le choix de la face suivante est ambigu. De plus, une flèche pourrait être bloquée par un élément invisible depuis l'angle de caméra actuel, ce qui frustre le joueur.
- **Alternative B : Trajectoire balistique 3D dans le monde** :
  La flèche quitte le bord et continue tout droit dans l'espace 3D monde jusqu'à l'infini ou jusqu'à heurter une autre partie concave du solide.
  *Inconvénients majeurs* : Complexité extrême de calcul d'intersections de rayons 3D avec tous les polyèdres de la scène, et dépendances croisées difficilement prévisibles pour le joueur.
- **Conclusion** : La règle par défaut est la plus élégante, la plus robuste et la plus fidèle à l'esprit du puzzle 3D épuré.

---

## c) Génération Inversée et Solveur Indépendant

### 1. Algorithme de Génération Inversée ("Solvable by Construction")
Pour garantir à 100 % qu'un niveau généré ne contient aucun verrouillage mutuel (deux flèches pointant l'une vers l'autre dans le même couloir) et possède une solution complète :
1. **Étape 1 : Forme et surfaces**
   Sélectionner une forme voxel connexe selon la recette du niveau et extraire ses régions planes.
2. **Étape 2 : Ordre de retrait cible**
   Déterminer le nombre cible de flèches `N` (borné par la surface disponible et les leviers de difficulté).
   Définir la séquence ordonnée de retrait : `E = [F_N, F_{N-1}, ..., F_2, F_1]`, où `F_1` sera la première flèche retirée par le joueur et `F_N` la dernière.
3. **Étape 3 : Placement à rebours (Backwards placement)**
   On place les flèches dans l'ordre chronologique inverse : d'abord `F_N`, puis `F_{N-1}`, ..., jusqu'à `F_1`.
   Pour placer la flèche `F_k` sur une face :
   - Choisir aléatoirement (avec la graine déterministe) une cellule libre `cell_2d` et une direction `direction_2d`.
   - **Condition impérative de validité :** Le balayage de `F_k` dans sa direction jusqu'au bord de la face ne doit croiser **AUCUNE flèche déjà placée** (`F_N, F_{N-1}, ..., F_{k+1}`).
   - Pourquoi cette condition est infaillible : Les flèches déjà placées sont celles qui seront retirées *après* `F_k` dans le jeu réel. En exigeant qu'aucune d'entre elles ne se trouve devant `F_k`, on garantit qu'au moment où le joueur doit retirer `F_k`, son couloir est parfaitement dégagé.
   - En revanche, les flèches placées *ultérieurement* dans l'algorithme (`F_{k-1}, ..., F_1`) ont le droit de se placer devant `F_k` et de la bloquer temporairement, car le joueur les aura déjà retirées avant d'arriver à `F_k` !
4. **Étape 4 : Contraintes physiques et espacement**
   - Une seule flèche par cellule de face.
   - Espacement minimal entre centres de flèches (au moins `0.9` cellule).
   - Taille visuelle minimale de flèche garantie (marge de 15 % par rapport aux arêtes).
5. **Étape 5 : Reproductibilité déterministe**
   Chaque niveau utilise une graine dédiée dérivée : `seed_level = hash(master_seed, level_index)`. Deux générations avec la même graine produisent un niveau bit-à-bit identique.

### 2. Solveur Indépendant (`ArrowHuntSolver`)
Le solveur est un module pur GDScript indépendant de tout nœud de scène ou caméra.
- **Principe de résolution par vagues (Wave Solver)** :
  1. État initial : ensemble de toutes les flèches du niveau.
  2. Vague `W = 0`.
  3. Identifier toutes les flèches dont le couloir est actuellement libre jusqu'au bord de la face.
  4. Si l'ensemble des flèches libres est vide et qu'il reste des flèches non retirées : **ÉCHEC** (blocage / insoluble).
  5. Sinon, retirer simultanément toutes les flèches libres identifiées, incrémenter `W`, et répéter l'étape 3 jusqu'à ce qu'il ne reste aucune flèche.
  6. Si toutes les flèches sont retirées : **SUCCÈS** (niveau résolu en `W` vagues).

### 3. Mesures et Métriques de Difficulté
Le solveur extrait automatiquement les métriques structurelles suivantes :
- `waves_count` : Nombre de vagues nécessaires pour vider entièrement le solide.
- `max_chain_length` : Longueur de la plus longue chaîne de dépendances de blocage direct (hauteur de l'arbre de dépendances).
- `initial_free_ratio` : Pourcentage de flèches libres au démarrage du niveau (`flèches_vague_1 / total_flèches`). Un ratio faible (15-25 %) crée un puzzle exigeant ; un ratio élevé (50-60 %) produit un jeu très accessible.
- `total_arrows` : Nombre total de flèches.
- `surface_density` : Ratio `total_arrows / total_exposed_cells`.

---

## d) Leviers de Difficulté et Courbe sur les Niveaux 1 à 20

### 1. Leviers d'Ajustement
1. **Complexité de la forme géométrique** :
   - Cube compact (faces convexes simples) -> Formes concaves avec marches, renfoncements et tunnels (pont, croix, escalier).
2. **Nombre de flèches et densité** :
   - 8 à 10 flèches sur les premiers niveaux tutoriels, augmentant progressivement jusqu'à 100-110 flèches sur les niveaux avancés (sous le plafond de confort de 150 flèches).
3. **Profondeur des chaînes de blocage** :
   - Chaînes de longueur 1 à 3 au début, atteignant 10 à 12 sur les niveaux 10 à 20.
4. **Répartition spatiale sur faces difficiles d'accès** :
   - Les faces supérieure et latérales directes sont les plus faciles d'accès.
   - Les faces inférieures (nécessitant de faire pivoter la caméra sous le solide), les faces en creux d'escalier et les faces internes de tunnel augmentent la friction d'exploration spatiale.

### 2. Grille de Progression Validée (50 Graines par Recette)

| Niveaux | Recette de Forme | Nb Flèches | Vagues Mesurées | Chaîne Max | Description Pédagogique |
|---|---|---:|---:|---:|---|
| **1** | Cube tutoriel `3x3x3` | 8 | 2 | 1 | Découverte : flèches libres évidentes, aucune rotation sous le sol requise. |
| **2** | Cube tutoriel `3x3x3` | 9 | 3 | 2 | Premier blocage simple : une flèche bloque une autre sur la même face. |
| **3** | Cube tutoriel `3x3x3` | 10 | 4 | 3 | Rotation 360° requise pour trouver la flèche libre sur une face arrière. |
| **4–6** | Cube dense `3x3x3` | 16, 25, 36 | 5 – 7 | 4 – 6 | Montée en densité sur toutes les 6 faces, exploration complète. |
| **7–9** | Coude en L (`elbow`) | 42 | 7 | 6 | Introduction des faces coplanaires fusionnées et de l'angle rentrant. |
| **10–12**| Escalier (`staircase`) | 73 – 87 | 11 – 13 | 10 – 12 | Faces étagées multiples, chaînes de dépendance profondes. |
| **13–15**| Croix 3D (`cross`) | 96 – 110 | 7 | 6 | Grande dispersion spatiale sur 12 faces extérieures orthogonales. |
| **16–18**| Pont / Arche (`bridge`)| 100 | 12 | 11 | Faces sous la voûte et sous la base, gymnastique de caméra 360°. |
| **19–20**| Tours jumelles (`towers`)| 100 | 12 – 13 | 11 | Deux sommets séparés par un fossé, faces étroites, haute concentration. |

---

## e) Caméra, Sol et Traitement de l'Espace

### 1. Surélévation du Solide et du Pivot de Caméra
- **Problème constaté** : En faisant pivoter la caméra vers le bas pour inspecter la face inférieure, le sol du décor salon et les murs masquent complètement la vue du solide.
- **Correction apportée** :
  - Le centre géométrique du solide et le pivot d'orbite de la caméra sont surélevés à **`Y = +5.5`**.
  - Le sol du décor salon est situé à **`FLOOR_Y = -3.65`**.
  - L'espace vertical de plus de 9 unités garantit que même avec un solide de hauteur 6 voxels et le rayon de cadrage maximal, la pièce flotte confortablement au centre de l'écran.

### 2. Déblocage Intégral du Tangage (Orbite 360° Quaternion / Trackball)
- En mode Arrow Hunt, **toutes les limites de pitch sont supprimées** (contrairement au mode campagne bridé à `-82° .. -35°`).
- Le joueur utilise un **trackball quaternion continu** sans singularité de cardan (Gimbal Lock) :
  - Rotation continue sans à-coups à travers les pôles zénith (`+Y`) et nadir (`-Y`).
  - Possibilité d'observer le solide exactement à la verticale depuis le dessus et exactement depuis le dessous.
- La campagne classique conserve ses bornes de tangage historiques intactes.

### 3. Masquage Non-Occultant du Décor Salon sous le Plancher
- **Justification technique de la méthode choisie sur le moteur Mobile de Godot** :
  - *Option shader de transparence / alpha blending* : Nécessite de passer tous les matériaux du décor salon en transparent ou de faire du discard dans le fragment shader, ce qui dégrade lourdement le fillrate sur les puces mobiles Tile-Based (Adreno, Mali, PowerVR).
  - *Option backface culling seul* : Insuffisante car le sol, le tapis et les plinthes ont une épaisseur volumique 3D fermée.
  - *Solution retenue (la plus légère et fluide)* : **Test de hauteur de la caméra par rapport à `FLOOR_Y`** avec bascule de visibilité (`visible = false`) et transition douce d'opacité ultra-courte (`0.12 s`).
  - **Hystérésis anti-scintillement** : Le décor se masque dès que la caméra descend sous `FLOOR_Y - 0.15`, et réapparaît uniquement lorsqu'elle remonte au-dessus de `FLOOR_Y + 0.15`. Le ciel procédural reste affiché en permanence à 360°. Coût GPU : **zéro surcoût**.

### 4. Cadrage et Maintien du Champ de Vision
- Calcul de la sphère englobante de rayon `R = (dimensions.length() * 0.5) * spacing`.
- Ajustement automatique de la distance de caméra `distance = R / sin(deg_to_rad(camera.fov * 0.5))` avec marge de 20 % pour que la forme ne soit jamais rognée par les bords de l'écran, quelle que soit son orientation.

### 5. Repères Écran-Monde après chaque Rotation de 90°
Les flèches sont **rigoureusement fixes dans l'espace monde**. Seule la caméra se déplace.
La projection à l'écran s'obtient par la base de la caméra :
`droite_ecran = camera_basis.x` et `haut_ecran = camera_basis.y`.

Tableau des projections après rotation canonique de 90° sans roulis :

| Angle Caméra | Vecteur Vue (Caméra -> Centre) | Droite Écran | Haut Écran | Observation Visuelle |
|---|---|---|---|---|
| **Face Avant (+Z)** | `-Z` | `+X` | `+Y` | Une flèche monde `+X` pointe vers la droite écran ; `+Y` pointe vers le haut écran. |
| **Flanc Droit (+X)** | `-X` | `-Z` | `+Y` | Une flèche monde `-Z` pointe vers la droite écran ; `+X` pointe vers la caméra. |
| **Face Arrière (-Z)**| `+Z` | `-X` | `+Y` | Une flèche monde `-X` pointe vers la droite écran ; `+X` pointe vers la gauche écran. |
| **Flanc Gauche (-X)**| `+X` | `+Z` | `+Y` | Une flèche monde `+Z` pointe vers la droite écran ; `+Y` pointe vers le haut écran. |
| **Zénith Plongeant** | `-Y` | `+X` | `-Z` | En regardant d'en haut, ce qui était horizontal monde reste horizontal écran, `-Z` devient le haut écran. |
| **Nadir Sous le Sol** | `+Y` | `+X` | `+Z` | En regardant d'en bas, ce qui était horizontal monde reste horizontal écran, `+Z` devient le haut écran. |

---

## f) Spécification Visuelle et Interaction

### 1. Forme Unique Uniforme et Lisibilité du Relief
- **Teinte unique et uniforme** : Le solide 3D est rendu dans **une seule nuance mate et sobre** (sans couleur par voxel, sans texture bruyante, sans facettes bariolées).
- **Lisibilité du volume et des arêtes** :
  - Biseau plan discret sur les arêtes des voxels (chanfrein plan géométrique, aucune surface courbée).
  - Éclairage directionnel doux couplé à une lumière ambiante hémisphérique calibrée pour que les faces à l'ombre et la face inférieure conservent un contraste suffisant avec les flèches.

### 2. Style des Flèches et Contraste Garanti
- Les flèches sont des motifs graphiques plats, fixés à la surface de chaque région avec un offset infime (`0.005` unité) pour éliminer tout z-fighting.
- Profil géométrique asymétrique prononcé (tête en pointe triangulaire nette, empennage droit) pour que l'orientation soit immédiatement reconnaissable sans confusion.
- Matériau de flèche non éclairé (`unshaded`) ou à émission subtile, garantissant un contraste constant contre la teinte du solide sur toutes les faces (y compris la face inférieure à l'ombre).

### 3. Empreinte après Retrait (Empty-Spot Imprint)
- Dès qu'une flèche est retirée, une **empreinte discrète** (fine bordure carrée évidée, mate, légèrement plus foncée ou gravée) reste visible à son emplacement initial.
- Cette empreinte permet au joueur de distinguer en un coup d'œil une cellule qui a été nettoyée avec succès d'une zone vierge qui n'a jamais contenu de flèche.

### 4. Sélection Tactile et Picking (Touch & Picking)
- **Détection de face par lancer de rayon (Raycast)** :
  - Le rayon part de la caméra vers le point de contact écran et ne peut toucher que les faces visibles orientées vers le joueur (Backface culling actif sur les colliders).
  - Les flèches situées sur les faces masquées ou arrière ne peuvent jamais être sélectionnées par erreur.
- **Zone de contact élargie (1.3×)** :
  - La zone de détection tactile de chaque flèche est agrandie de **30 %** par rapport à son dessin visuel.
  - En cas de tap entre deux flèches sur la même face, la flèche dont l'ancre locale est **la plus proche du point d'impact** est sélectionnée.
- **Taille minimale à l'écran** :
  - À la distance de zoom par défaut sur profil portrait 720×1280, une flèche mesure au minimum **24 à 32 pixels** et sa cible tactile couvre au moins **44 dp**, garantissant un tap confortable au pouce sans fausse manœuvre.
- **Tap sur surface vide ou déjà nettoyée** :
  - Aucun déclenchement de déplacement ; micro-retour feutré optionnel.

### 5. Interface Utilisateur (HUD), Indice et Victoire
- **Compteur de flèches** :
  - Affichage clair et épuré en haut d'écran : `Flèches restantes : X / Total`.
  - Indicateur discret optionnel par côté récapitulant les faces encore garnies.
- **Bouton Indice (HINT)** :
  - Lorsque le joueur active l'indice :
    1. Le solveur logique identifie une flèche **actuellement libre** (dont le couloir est vide).
    2. La caméra pivote en douceur pour faire face à la région concernée.
    3. La flèche libre identifiée pulse avec une lueur dorée bienveillante.
    4. **L'indice ne retire jamais la flèche à la place du joueur** ; le joueur doit appuyer dessus lui-même.
- **Écran de Complétion** :
  - Dès le retrait de la dernière flèche, le panneau de victoire s'affiche, le son carillon de victoire retentit, avec le bilan d'étoiles de maîtrise et le bouton pour charger le niveau suivant.

---

## g) Phase 2 — Formes à Faces Planes Inclinées (Conception Théorique)

*(Cette section est purement une étude de conception préalable, sans implémentation en Phase 1).*

### 1. Généralisation aux Polyèdres Non-Orthogonaux
En Phase 2, le jeu pourra intégrer des solides à faces inclinées :
- Prismes triangulaires et trapézoïdaux
- Pyramides à base carrée ou polygonale
- Polyèdres facettés et gemmes semi-régulières

### 2. Repère Local 2D sur Polygone Plan
Chaque face plane inclinée est définie par :
- Un polygone 2D dans son propre plan défini par ses sommets `[P_0, P_1, ..., P_m]`.
- Une normale unitaire `n` et un repère orthonormal `(u, v)` dans le plan de la face.
- L'ancre d'une flèche est un point `(u, v) ∈ ℝ²` situé strictement à l'intérieur du polygone.
- Sa direction de déplacement est un vecteur unitaire 2D `d ∈ ℝ²` contraint le long d'orientations discrétisées autorisées (par exemple multiples de 30° ou 60° selon la symétrie de la face).

### 3. Test de Balayage Continu 2D
Sur une face polygonale arbitraire, le balayage discret de cellules est remplacé par un test géométrique continu :
- L'empreinte de la flèche balaie un rectangle orienté `R(t) = ancre + t * d * longueur` de largeur `w`.
- On calcule l'intersection de ce couloir avec :
  1. Tous les segments de contour du polygone de face (déterminant la distance de sortie `t_sortie`).
  2. Les boîtes englobantes ou disques de collision de toutes les autres flèches actives présentes sur cette face.
- La flèche est bloquée si un obstacle actif intersecte le couloir avec `t_obstacle < t_sortie`. Sinon, elle est libre.

### 4. Risques et Défis Identifiés
1. **Coins aigus et sommets étroits** :
   Sur les triangles d'une pyramide, la surface se rétrécit fortement vers le sommet, rendant difficile le placement de flèches sans franchir les arêtes.
2. **Distorsion projective sous la caméra** :
   Les faces inclinées subissent un raccourcissement perspectif (foreshortening) important selon l'angle d'observation, pouvant altérer la lisibilité des directions de flèches.
3. **Complexité du solveur et de la génération inversée** :
   Le placement à rebours continu nécessite des calculs de clipping polygonal plus lourds que la simple traversée de grille entière, imposant un pré-calcul hors-ligne ou un partitionnement spatial optimisé.

---

## h) Questions Ouvertes pour Validation Utilisateur

Avant de figer les détails secondaires lors des étapes ultérieures, voici les questions ouvertes soumises à ton arbitrage :

1. **Intégration du sélecteur de mode dans l'accueil :**
   Préfères-tu que le jeu continue de démarrer directement sur la campagne classique avec un bouton d'accès au mode Arrow Hunt dans le bandeau supérieur, ou souhaites-tu à terme un écran d'accueil d'ouverture permettant de choisir d'emblée entre "Campagne Classique (Cubes 3D)" et "Arrow Hunt (Formes & Flèches)" ?
2. **Palette de couleur pour la teinte unique du solide :**
   Quelle nuance monochrome a ta préférence pour le matériau du solide ?
   - *Option A (Moderne épurée)* : Bleu ardoise / pétrole sobre (`#2C3E50`) avec flèches blanc ivoire et empreinte gris anthracite.
   - *Option B (Zen minérale)* : Albâtre / pierre calcaire chaude (`#EAE6DF`) avec flèches marine profond et empreinte beige discret.
   - *Option C (Terre cuite atelier)* : Terracotta mate (`#B35446`) avec flèches crème.
3. **Comportement tactile sur surface nue ou vidée :**
   Lorsqu'un tap touche une zone sans flèche ou une cellule déjà nettoyée, préfères-tu un silence absolu sans aucune réaction, ou un très discret micro-retour sonore feutré (bruit d'effleurement mat) ?
4. **Modèle de déblocage des indices (Hint) :**
   L'indice doit-il être gratuit et illimité avec un simple temps de recharge (cooldown de 5 secondes), ou intégrer le visionnage d'une publicité récompensée (comme dans le système d'indices de la campagne existante) ?

---

## i) Plan d'Implémentation par Étapes et Protocole de Test

Chaque étape est validée en exécutant obligatoirement la suite complète des tests Godot sans régression :
```bash
/tmp/godot_runner --headless --path . --script res://tests/run_tests.gd
/tmp/godot_runner --headless --path . --script res://tests/smoke_gameplay.gd
/tmp/godot_runner --headless --path . --script res://tests/test_gestures.gd
/tmp/godot_runner --headless --path . --script res://tests/test_tap_stress.gd
/tmp/godot_runner --headless --path . --script res://tests/test_blocked_drift.gd
```

### Étape 1 : Fondations Logiques et Modèle de Données
- Définition des structures `ArrowHuntShape`, `ArrowFaceRegion`, `SurfaceArrow` et `ArrowHuntLevel`.
- Algorithme d'extraction des faces de voxels exposées et fusion des cellules coplanaires adjacentes.
- Bases tangentes orthonormales directes et conversion coordonnées monde <-> coordonnées locales 2D.
- Tests unitaires complets sur la connexité des formes, l'extraction des faces et les bases tangentes.

### Étape 2 : Balayage, Règles de Blocage et Solveur par Vagues
- Implémentation du balayage de grille `ArrowHuntGrid` avec détection d'obstacles et bords.
- Gestion atomique du retrait libre et de la condition de victoire (`remaining == 0`).
- Solveur autonome `ArrowHuntSolver` résolvant les niveaux par vagues successives et calculant les métriques (vagues, chaîne maximale, densité).
- Tests des cas limites : flèches en bordure, lignes parallèles, diagonales, trous et concavités, isolation stricte sans accès caméra.

### Étape 3 : Générateur Inversé et Validation Déterministe
- Algorithme de placement à rebours ("solvable by construction") garantissant l'absence de deadlock.
- Définition des 6 recettes de formes (cube, coude, escalier, croix, pont, tours).
- Génération déterministe par graine (`seed`).
- Suite de tests vérifiant 50 graines par recette (100 % de taux de résolution par le solveur indépendant).

### Étape 4 : Caméra Orbitale 360°, Pivot Élevé et Gestion du Sol
- Surélévation du solide et du pivot à `Y = +5.5`.
- Orbite quaternion continue (trackball) sans limitation de tangage pour inspection zénithale et sous le sol.
- Masquage automatique du décor salon sous `FLOOR_Y = -3.65` avec hystérésis `±0.15` et fade doux `0.12 s`.
- Cadrage automatique par sphère englobante évitant tout découpage lors des rotations.
- Tests de franchissement des pôles et de continuité quaternion.

### Étape 5 : Rendu Visuel Uniforme, Flèches et Empreintes
- Maillage unique du solide avec matériau uniforme mat partagé et biseau plan d'arêtes.
- Instanciation optimisée des flèches statiques via `MultiMesh` pour garantir la fluidité sur mobile.
- Matériau de flèche contrasté non éclairé.
- Affichage de l'empreinte en creux mate après chaque retrait.
- Animation de blocage (glissade, flash rouge, retour amorti sans dérive) et de sortie (glissade au-delà du bord, disparition).

### Étape 6 : Système de Picking Tactile et Confort Mobile
- Lancer de rayon (raycast) sur la surface visible du solide.
- Zone de sélection agrandie à 1.3× et sélection de la flèche la plus proche sur la face touchée.
- Calibrage des tailles minimales à l'écran (minimum 24-32 px et 44 dp).
- Protection absolue contre le déclenchement d'un tap lors d'un geste de rotation ou de pincement.

### Étape 7 : Interface Utilisateur (HUD), Indice et Sauvegarde
- HUD dédié : compteur de flèches restantes (`X / Total`) et bouton Indice.
- Système d'indice orientant la caméra vers une flèche libre et déclenchant une pulsation dorée sans la retirer.
- Gestion de la persistance avec champ dédié dans la sauvegarde (`arrow_hunt_unlocked_level`).
- Intégration dans la boucle de jeu principale avec transition fluide et bouton de retour.
