class_name ArrowHuntSolveResult
extends RefCounted
## Output of ArrowHuntSolver.solve(): removal waves (arrows free at the same
## time) and the longest blocker chain.

var solvable := false
var waves: Array[Array] = []
var chain_depth := 0
var remaining := 0
var wave_count := 0
