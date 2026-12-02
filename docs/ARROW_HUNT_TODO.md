# Arrow Hunt implementation TODO

Cette liste suit les décisions approuvées dans `ARROW_HUNT_DESIGN.md`. Les suites complètes sont exécutées après chaque phase logique. L'essai sur téléphone reste requis pour confirmer le confort tactile, la lisibilité et les performances réelles.

## Avancement

- [x] Étape 1 — types de données, validation de forme et extraction des régions planes.
- [x] Étape 2 — état indépendant, balayage des couloirs, retrait atomique et solveur par vagues.
- [x] Étape 3 — six recettes, génération déterministe, cinq fixtures, niveaux 1–20 et mesures sur 50 graines par recette.
- [x] Prototype tactile — forme simple, flèches plates, sélection, rebond bloqué et retrait libre, intégré à la scène jouable.
- [x] Rendu et sélection — enveloppe voxel, glyphes et empreintes groupés, picking écran restreint à la face touchée.
- [x] Retours et progression — pool de retrait et combo existants, compteur, indice libre, victoire et progression séparée.
- [x] Caméra et décor — orbite trackball, tests de pôles, cadrage, hystérésis et fondu du décor.
- [x] Vérification automatisée — quatre suites, signatures des 100 niveaux de campagne inchangées, scène Arrow Hunt chargée sans erreur.
- [x] Export — APK Android debug créé et vérifié : `build/cube-away-arrow-hunt-preview.apk`.
- [ ] Essai sur téléphone — confort tactile, lisibilité, orbite sous les pôles, indices, haptique et FPS ; non effectué dans cette session.

## Contraintes de livraison

- Ne pas changer `PuzzleGrid`, la campagne, ses niveaux, ses règles de sortie, ses sauvegardes existantes ni les gestes du mode actuel.
- Les flèches ne sortent que dans leur plan cardinal et quittent le bord de leur région.
- Les règles sont validées avant les animations ; les visuels n'écrivent jamais l'état logique.
- Plafond dur de 240 flèches, avec les niveaux 1–20 sous environ 150 avant le test tactile.
- Conserver le mode Arrow Hunt isolé et initialiser `arrow_hunt_unlocked_level` à 0.
- Garder les commentaires, textes de documentation et explications ajoutés en français ; noms de fonctions et variables en snake_case.
