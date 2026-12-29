package main

func SomaDosDigitos(n int) int {
	if n < 10 {
		return 1
	}
	return n%10 + SomaDosDigitos(n/10)
}
