package main

func Passos(n int) int {
	passos := 0
	for true {
		if n <= 1 {
			return passos
		}
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		passos++
	}
}
