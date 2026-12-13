package main

import "fmt"

type Tamanho int

const (
	Indefinido Tamanho = iota
	P
	M
	G
	GG
)

var tamanhos = map[string]Tamanho{"P": P, "M": M, "G": G, "GG": GG}

// Não tira espaços nem passa para maiúsculas.
func LerTamanho(texto string) (Tamanho, error) {
	t, ok := tamanhos[texto]
	if !ok {
		return Indefinido, fmt.Errorf("tamanho desconhecido: %q", texto)
	}
	return t, nil
}
