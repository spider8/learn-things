package main

func Steps(n int) int {
	steps := 0
	for true {
		if n <= 1 {
			return steps
		}
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		steps++
	}
}
