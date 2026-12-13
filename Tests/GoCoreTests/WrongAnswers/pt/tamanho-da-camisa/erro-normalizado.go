package main

import (
	"fmt"
	"strings"
)

type Tamanho int

const (
	Indefinido Tamanho = iota
	P
	M
	G
	GG
)

func LerTamanho(texto string) (Tamanho, error) {
	texto = strings.ToUpper(strings.TrimSpace(texto))
	switch texto {
	case "P":
		return P, nil
	case "M":
		return M, nil
	case "G":
		return G, nil
	case "GG":
		return GG, nil
	}
	return Indefinido, fmt.Errorf("tamanho desconhecido: %q", texto)
}
