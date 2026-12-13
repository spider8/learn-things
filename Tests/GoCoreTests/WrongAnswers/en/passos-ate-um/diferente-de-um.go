package main

// Uses n != 1 in the condition: with 0 or negative numbers, the loop never ends.
func Steps(n int) int {
	steps := 0
	for n != 1 {
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		steps++
	}
	return steps
}
