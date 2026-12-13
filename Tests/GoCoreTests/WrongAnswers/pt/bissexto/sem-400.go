package main

// Esquece a exceção da exceção: 2000 sai como não bissexto.
func Bissexto(ano int) bool {
	return ano%4 == 0 && ano%100 != 0
}
