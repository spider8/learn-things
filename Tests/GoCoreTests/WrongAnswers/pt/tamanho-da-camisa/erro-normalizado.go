package main

import (
	"fmt"
	"strings"
)

type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

func ParseSize(text string) (Size, error) {
	text = strings.ToUpper(strings.TrimSpace(text))
	switch text {
	case "P":
		return S, nil
	case "M":
		return M, nil
	case "G":
		return L, nil
	case "GG":
		return XL, nil
	}
	return Undefined, fmt.Errorf("tamanho desconhecido: %q", text)
}
