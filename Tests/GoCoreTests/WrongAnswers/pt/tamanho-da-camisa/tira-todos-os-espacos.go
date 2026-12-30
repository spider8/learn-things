package main

import (
	"fmt"
	"strings"
)

// Tamanho é o tamanho de uma camisa. O valor zero é Indefinido.
type Tamanho int

const (
	Indefinido Tamanho = iota
	P
	M
	G
	GG
)

var tamanhos = map[string]Tamanho{"P": P, "M": M, "G": G, "GG": GG}

// LerTamanho converte o texto de um formulário num Tamanho.
func LerTamanho(texto string) (Tamanho, error) {
	t, ok := tamanhos[strings.ToUpper(strings.ReplaceAll(texto, " ", ""))]
	if !ok {
		return Indefinido, fmt.Errorf("tamanho desconhecido: %q", texto)
	}
	return t, nil
}
