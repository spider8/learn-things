package main

import (
	"errors"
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
	if texto == "" {
		return Indefinido, errors.New("tamanho vazio")
	}
	t, ok := tamanhos[strings.ToUpper(strings.TrimSpace(texto))]
	if !ok {
		return Indefinido, fmt.Errorf("tamanho desconhecido: %q", texto)
	}
	return t, nil
}
