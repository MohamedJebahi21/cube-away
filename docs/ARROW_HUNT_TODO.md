# Liste de travail — Arrow Hunt

> **Note de statut (2026-12-03) :** Liste de suivi de conception, susceptible d’être en retard sur le code. Vérifier l’implémentation dans `scripts/core/`, `scripts/game/arrow_hunt_mode.gd`, `scripts/visuals/arrow_hunt_renderer.gd` et [le guide d’architecture IA](AI_TOOL_GUIDE.md) avant de traiter une case comme une tâche encore ouverte.

Cette liste suit la conception de `ARROW_HUNT_DESIGN.md`. La campagne classique reste isolée ; les règles de résolution d'Arrow Hunt ne dépendent jamais de la caméra.

## Mode Arrow Hunt — fondations

- [x] Types de données, validation des formes voxel et extraction des régions planes.
- [x] État logique indépendant, balayage des couloirs, retrait atomique et solveur indépendant par vagues.
- [x] Six recettes géométriques déterministes, cinq niveaux de démonstration et mesures de difficulté.
- [x] Sélection tactile limitée à la face visible, rebond bloqué, retrait libre, empreintes des flèches retirées et indice gratuit.
- [x] Rendu à faces planes, flèches et empreintes groupées, caméra trackball et progression séparée.
- [x] Vérifier que les signatures des 100 niveaux de campagne classique restent inchangées.

## Améliorations demandées et réalisées

- [x] **Donner une raison de jouer avec précision** — mode Challenge facultatif avec limite de tentatives, compteur visible et classement de 1 à 3 étoiles selon l'efficacité. Le mode Zen reste actif par défaut : aucune défaite ni perte d'étoiles causée par les flèches bloquées.
- [x] **Renforcer le retour sensoriel** — sons de retrait sur une gamme pentatonique avec variation de combo, effet directionnel à la sortie et retour haptique différencié pour les actions principales.
- [x] **Ajouter des silhouettes mémorables** — trois nouvelles formes voxel à faces planes : cœur, canard et tasse. Elles complètent les recettes géométriques existantes sans changer la campagne classique.
- [x] **Ajouter une progression et des objets à débloquer** — meilleur score par niveau conservé, total d'étoiles enregistré, quatre styles de flèches sélectionnables et déverrouillés à des seuils croissants.
- [x] **Étendre la progression Arrow Hunt** — six niveaux thématiques ajoutés; le menu affiche désormais le nombre réel de niveaux.
- [x] **Protéger la génération** — aucune flèche de secours n'est ajoutée sans test de dégagement; les niveaux thématiques évitent la chaîne artificielle qui pouvait créer une boucle de blocage. Le solveur indépendant vérifie la génération dans les tests.
- [x] **Ajouter les tests et cette liste** — vérifications de génération, de résolution, du score, des sauvegardes et des déverrouillages.

## Vérification manuelle requise sur Android

- [ ] Vérifier le confort du mode Challenge, les limites, la défaite et le retour au mode Zen.
- [ ] Vérifier l'attribution des étoiles après plusieurs reprises et le déverrouillage des styles aux seuils prévus.
- [ ] Comparer les retours audio/haptiques sur un téléphone réel et confirmer que l'effet directionnel reste lisible sans gêne.
- [ ] Jouer les trois silhouettes thématiques sur appareil, avec la rotation complète et les faces inférieures.
- [ ] Mesurer les performances sur un téléphone Android d'entrée de gamme.
- [ ] Confirmer le confort tactile, la lisibilité à toutes les orientations, l'absence d'occlusion du sol et le cadrage complet du solide.

Les tests automatisés valident les règles et la génération, mais ne remplacent pas ces vérifications tactiles, visuelles et de performance sur appareil réel. Aucun essai Android réel ni export signé n'a été effectué pour cette mise à jour.
