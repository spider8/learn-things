package main

// Usa n != 1 na condição: com 0 ou negativos, o laço nunca termina.
func Passos(n int) int {
	passos := 0
	for n != 1 {
		if n%2 == 0 {
			n /= 2
		} else {
			n = 3*n + 1
		}
		passos++
	}
	return passos
}
