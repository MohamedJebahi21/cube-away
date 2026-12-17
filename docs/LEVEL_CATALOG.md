# Classic Blocks level catalog

This lists the Classic Blocks mode. Arrow Hunt levels are in `data/campaign/` ([Arrow Hunt design](ARROW_HUNT_DESIGN.md#content)).

Generated from `LevelCatalog.get_level()` by Godot 4.7.2. `Free` counts cubes removable at the start; `Waves` counts simultaneous-clear passes under the puzzle rules. Difficulty is derived from dependency depth, initial-choice scarcity, path-constraint density, direction variety, and branching blockers. `Order bits` is a lower bound from permutations inside simultaneous-clear waves, not an exact count of every valid solution order. These are structural estimates, not a substitute for player playtests.

Levels 1–5 are hand-authored. Levels 6–100 use connected polycube motifs and layer-specific signed X/Z potentials. Arrows remain horizontal; each layer is acyclic and the campaign uses all four horizontal directions. Cube counts rise by one at every level.

## Getting Started

| Level | Name / motif | Difficulty | Cubes | Free | Waves | Order bits | Score |
|---:|---|---|---:|---:|---:|---:|---:|
| 1 | First Light | Very Easy | 10 | 3 | 3 | 9.8 | 0.478 |
| 2 | Crossroads | Easy | 14 | 4 | 4 | 16.1 | 0.542 |
| 3 | The Vault | Easy | 18 | 3 | 4 | 24.2 | 0.570 |
| 4 | Prism | Easy | 22 | 4 | 4 | 33.3 | 0.549 |
| 5 | Monolith | Medium | 26 | 3 | 5 | 41.0 | 0.642 |
| 6 | Crossing paths 01 | Easy | 27 | 7 | 5 | 43.6 | 0.582 |
| 7 | Rising staircase 01 | Medium | 28 | 6 | 6 | 43.6 | 0.615 |
| 8 | Stacked towers 01 | Easy | 29 | 7 | 5 | 49.2 | 0.578 |
| 9 | Open bridge 01 | Medium | 30 | 6 | 6 | 47.6 | 0.660 |
| 10 | Layered core 01 | Medium | 31 | 6 | 6 | 48.2 | 0.662 |
| 11 | Crossing paths 02 | Easy | 32 | 7 | 5 | 54.8 | 0.588 |
| 12 | Rising staircase 02 | Medium | 33 | 5 | 6 | 53.2 | 0.680 |
| 13 | Stacked towers 02 | Easy | 34 | 8 | 5 | 64.4 | 0.580 |
| 14 | Open bridge 02 | Medium | 35 | 7 | 6 | 62.5 | 0.654 |
| 15 | Layered core 02 | Medium | 36 | 7 | 6 | 63.0 | 0.643 |
| 16 | Crossing paths 03 | Medium | 37 | 5 | 5 | 68.6 | 0.643 |
| 17 | Rising staircase 03 | Medium | 38 | 5 | 6 | 67.7 | 0.677 |
| 18 | Stacked towers 03 | Medium | 39 | 6 | 6 | 72.8 | 0.676 |
| 19 | Open bridge 03 | Medium | 40 | 6 | 6 | 73.0 | 0.674 |
| 20 | Layered core 03 | Hard | 41 | 5 | 6 | 76.3 | 0.695 |

## Building Skills

| Level | Name / motif | Difficulty | Cubes | Free | Waves | Order bits | Score |
|---:|---|---|---:|---:|---:|---:|---:|
| 21 | Crossing paths 01 | Hard | 42 | 4 | 7 | 73.0 | 0.750 |
| 22 | Rising staircase 01 | Hard | 43 | 6 | 7 | 72.6 | 0.723 |
| 23 | Stacked towers 01 | Medium | 44 | 9 | 5 | 90.3 | 0.600 |
| 24 | Open bridge 01 | Hard | 45 | 6 | 7 | 85.1 | 0.732 |
| 25 | Layered core 01 | Hard | 46 | 5 | 7 | 83.2 | 0.742 |
| 26 | Crossing paths 02 | Hard | 47 | 7 | 7 | 89.7 | 0.722 |
| 27 | Rising staircase 02 | Hard | 48 | 9 | 7 | 89.4 | 0.700 |
| 28 | Stacked towers 02 | Medium | 49 | 8 | 5 | 106.7 | 0.622 |
| 29 | Open bridge 02 | Hard | 50 | 7 | 7 | 101.2 | 0.732 |
| 30 | Layered core 02 | Hard | 51 | 6 | 7 | 101.4 | 0.742 |
| 31 | Crossing paths 03 | Hard | 52 | 7 | 7 | 104.5 | 0.733 |
| 32 | Rising staircase 03 | Hard | 53 | 6 | 7 | 103.1 | 0.738 |
| 33 | Stacked towers 03 | Hard | 54 | 7 | 7 | 114.8 | 0.737 |
| 34 | Open bridge 03 | Hard | 55 | 7 | 7 | 118.4 | 0.737 |
| 35 | Layered core 03 | Hard | 56 | 6 | 7 | 115.8 | 0.750 |
| 36 | Crossing paths 04 | Hard | 57 | 6 | 7 | 119.1 | 0.755 |
| 37 | Rising staircase 04 | Hard | 58 | 8 | 7 | 122.7 | 0.728 |
| 38 | Stacked towers 04 | Hard | 59 | 6 | 7 | 126.2 | 0.757 |
| 39 | Open bridge 04 | Hard | 60 | 5 | 7 | 129.0 | 0.770 |
| 40 | Layered core 04 | Hard | 61 | 4 | 7 | 130.0 | 0.781 |

## Advanced Thinking

| Level | Name / motif | Difficulty | Cubes | Free | Waves | Order bits | Score |
|---:|---|---|---:|---:|---:|---:|---:|
| 41 | Crossing paths 01 | Medium | 62 | 9 | 6 | 139.7 | 0.673 |
| 42 | Rising staircase 01 | Hard | 63 | 9 | 7 | 139.4 | 0.725 |
| 43 | Stacked towers 01 | Medium | 64 | 10 | 6 | 149.1 | 0.687 |
| 44 | Open bridge 01 | Expert | 65 | 9 | 8 | 141.9 | 0.794 |
| 45 | Layered core 01 | Expert | 66 | 7 | 8 | 144.8 | 0.792 |
| 46 | Crossing paths 02 | Expert | 67 | 8 | 8 | 147.1 | 0.794 |
| 47 | Rising staircase 02 | Hard | 68 | 11 | 8 | 153.7 | 0.762 |
| 48 | Stacked towers 02 | Hard | 69 | 10 | 6 | 165.2 | 0.691 |
| 49 | Open bridge 02 | Expert | 70 | 9 | 8 | 162.0 | 0.797 |
| 50 | Layered core 02 | Expert | 71 | 8 | 8 | 161.5 | 0.807 |
| 51 | Crossing paths 03 | Expert | 72 | 8 | 8 | 164.9 | 0.808 |
| 52 | Rising staircase 03 | Hard | 73 | 8 | 8 | 162.5 | 0.784 |
| 53 | Stacked towers 03 | Medium | 74 | 10 | 6 | 183.5 | 0.686 |
| 54 | Open bridge 03 | Expert | 75 | 9 | 8 | 176.6 | 0.802 |
| 55 | Layered core 03 | Expert | 76 | 9 | 8 | 177.0 | 0.800 |
| 56 | Crossing paths 04 | Expert | 77 | 9 | 8 | 185.0 | 0.803 |
| 57 | Rising staircase 04 | Hard | 78 | 10 | 8 | 183.0 | 0.788 |
| 58 | Stacked towers 04 | Hard | 79 | 9 | 7 | 194.0 | 0.751 |
| 59 | Open bridge 04 | Expert | 80 | 9 | 8 | 194.6 | 0.805 |
| 60 | Layered core 04 | Expert | 81 | 9 | 8 | 197.4 | 0.806 |

## Expert Challenges

| Level | Name / motif | Difficulty | Cubes | Free | Waves | Order bits | Score |
|---:|---|---|---:|---:|---:|---:|---:|
| 61 | Crossing paths 01 | Hard | 82 | 9 | 7 | 200.3 | 0.748 |
| 62 | Rising staircase 01 | Expert | 83 | 9 | 9 | 191.3 | 0.844 |
| 63 | Stacked towers 01 | Hard | 84 | 13 | 7 | 211.3 | 0.729 |
| 64 | Open bridge 01 | Expert | 85 | 9 | 9 | 201.1 | 0.862 |
| 65 | Layered core 01 | Expert | 86 | 8 | 9 | 205.3 | 0.854 |
| 66 | Crossing paths 02 | Expert | 87 | 10 | 8 | 216.5 | 0.800 |
| 67 | Rising staircase 02 | Expert | 88 | 11 | 9 | 205.1 | 0.838 |
| 68 | Stacked towers 02 | Hard | 89 | 12 | 7 | 227.5 | 0.740 |
| 69 | Open bridge 02 | Expert | 90 | 10 | 9 | 219.0 | 0.861 |
| 70 | Layered core 02 | Expert | 91 | 8 | 9 | 221.4 | 0.867 |
| 71 | Crossing paths 03 | Expert | 92 | 10 | 8 | 232.3 | 0.805 |
| 72 | Rising staircase 03 | Expert | 93 | 8 | 9 | 222.2 | 0.863 |
| 73 | Stacked towers 03 | Hard | 94 | 11 | 7 | 244.9 | 0.747 |
| 74 | Open bridge 03 | Expert | 95 | 10 | 9 | 237.0 | 0.861 |
| 75 | Layered core 03 | Expert | 96 | 9 | 9 | 240.2 | 0.868 |
| 76 | Crossing paths 04 | Expert | 97 | 10 | 9 | 242.6 | 0.858 |
| 77 | Rising staircase 04 | Expert | 98 | 11 | 9 | 243.0 | 0.851 |
| 78 | Stacked towers 04 | Hard | 99 | 9 | 7 | 262.8 | 0.765 |
| 79 | Open bridge 04 | Expert | 100 | 10 | 9 | 256.0 | 0.863 |
| 80 | Layered core 04 | Expert | 101 | 10 | 9 | 256.6 | 0.865 |

## Master Challenges

| Level | Name / motif | Difficulty | Cubes | Free | Waves | Order bits | Score |
|---:|---|---|---:|---:|---:|---:|---:|
| 81 | Crossing paths 01 | Expert | 102 | 8 | 9 | 265.0 | 0.875 |
| 82 | Rising staircase 01 | Expert | 103 | 6 | 9 | 254.3 | 0.896 |
| 83 | Stacked towers 01 | Hard | 104 | 10 | 7 | 282.3 | 0.761 |
| 84 | Open bridge 01 | Expert | 105 | 10 | 9 | 273.6 | 0.868 |
| 85 | Layered core 01 | Expert | 106 | 8 | 9 | 268.2 | 0.874 |
| 86 | Crossing paths 02 | Expert | 107 | 8 | 9 | 279.5 | 0.882 |
| 87 | Rising staircase 02 | Expert | 108 | 9 | 9 | 280.5 | 0.873 |
| 88 | Stacked towers 02 | Expert | 109 | 9 | 9 | 291.8 | 0.875 |
| 89 | Open bridge 02 | Expert | 110 | 9 | 9 | 293.8 | 0.879 |
| 90 | Layered core 02 | Expert | 111 | 6 | 9 | 292.8 | 0.896 |
| 91 | Crossing paths 03 | Expert | 112 | 8 | 9 | 298.8 | 0.882 |
| 92 | Rising staircase 03 | Expert | 113 | 5 | 9 | 292.4 | 0.907 |
| 93 | Stacked towers 03 | Expert | 114 | 8 | 9 | 305.5 | 0.886 |
| 94 | Open bridge 03 | Expert | 115 | 7 | 9 | 305.8 | 0.894 |
| 95 | Layered core 03 | Expert | 116 | 6 | 9 | 307.9 | 0.901 |
| 96 | Crossing paths 04 | Expert | 117 | 8 | 9 | 316.4 | 0.889 |
| 97 | Rising staircase 04 | Expert | 118 | 7 | 9 | 317.6 | 0.895 |
| 98 | Stacked towers 04 | Expert | 119 | 6 | 9 | 321.0 | 0.905 |
| 99 | Open bridge 04 | Expert | 120 | 6 | 9 | 321.8 | 0.905 |
| 100 | Layered core 04 | Expert | 121 | 7 | 9 | 331.0 | 0.898 |
