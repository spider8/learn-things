package main

// SomaDosDigitos soma os dígitos de n: 1984 dá 22.
func SomaDosDigitos(n int) int {
	if n <= 10 {
		return n
	}
	return n%10 + SomaDosDigitos(n/10)
}
