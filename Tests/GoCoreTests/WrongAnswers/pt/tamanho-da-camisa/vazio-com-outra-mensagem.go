package main

import (
	"errors"
	"fmt"
	"strings"
)

// Size é o tamanho de uma camisa. O valor zero é Undefined.
type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

var sizes = map[string]Size{"P": S, "M": M, "G": L, "GG": XL}

// ParseSize converte o texto de um formulário num Size.
func ParseSize(text string) (Size, error) {
	if text == "" {
		return Undefined, errors.New("tamanho vazio")
	}
	s, ok := sizes[strings.ToUpper(strings.TrimSpace(text))]
	if !ok {
		return Undefined, fmt.Errorf("tamanho desconhecido: %q", text)
	}
	return s, nil
}
