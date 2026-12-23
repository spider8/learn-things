package main

func Steps(n int) int {
	if n <= 1 {
		return 0
	}
	if n%2 == 0 {
		return 1 + Steps(n/2)
	}
	return 1 + Steps(3*n+1)
}
