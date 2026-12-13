package main

// Passos conta quantos passos n leva até 1: um par é dividido por 2, um ímpar vira 3n + 1.
func Passos(n int) int {
	passos := 0
	for {
		if n <= 1 {
			break
		}
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		passos++
	}
	return passos
}
