package main

// Score gives 3 points per hit and takes 1 away per miss.
func Score(hits int, misses int) int {
	score := hits * 3
	score = score - misses
	return score
}
