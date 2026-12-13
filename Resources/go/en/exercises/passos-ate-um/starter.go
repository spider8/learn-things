package main

// Steps counts how many steps n takes to reach 1: an even number is halved, an odd one becomes 3n + 1.
func Steps(n int) int {
	steps := 0
	for {
		if n <= 1 {
			break
		}
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		steps++
	}
	return steps
}
