package main

func Passos(n int) int {
	if n <= 1 {
		return 0
	}
	if n%2 == 0 {
		return 1 + Passos(n/2)
	}
	return 1 + Passos(3*n+1)
}
