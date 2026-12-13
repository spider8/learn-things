package main

import "strings"

// Split por um espaço cria palavras vazias quando há espaços repetidos.
func ContarPalavras(texto string) map[string]int {
	contagem := map[string]int{}
	for _, p := range strings.Split(texto, " ") {
		contagem[strings.ToLower(p)]++
	}
	return contagem
}
