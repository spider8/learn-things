package main

import "fmt"

type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

var sizes = map[string]Size{"P": S, "M": M, "G": L, "GG": XL}

// Não tira espaços nem passa para maiúsculas.
func ParseSize(text string) (Size, error) {
	s, ok := sizes[text]
	if !ok {
		return Undefined, fmt.Errorf("tamanho desconhecido: %q", text)
	}
	return s, nil
}
