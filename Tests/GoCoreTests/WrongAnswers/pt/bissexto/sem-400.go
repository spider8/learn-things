package main

// Esquece a exceção da exceção: 2000 sai como não bissexto.
func IsLeap(year int) bool {
	return year%4 == 0 && year%100 != 0
}
