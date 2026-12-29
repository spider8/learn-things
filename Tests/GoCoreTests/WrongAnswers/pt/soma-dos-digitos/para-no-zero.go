package main

func SomaDosDigitos(n int) int {
	if n%10 == 0 {
		return 0
	}
	return n%10 + SomaDosDigitos(n/10)
}
