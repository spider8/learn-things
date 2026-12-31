package main

// Score dá 3 pontos por acerto e tira 1 por erro.
func Score(hits int, misses int) int {
	score := hits * 3
	score = score - misses
	return score
}
