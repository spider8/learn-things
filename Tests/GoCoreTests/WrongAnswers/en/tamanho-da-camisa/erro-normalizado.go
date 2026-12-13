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
	case "S":
		return S, nil
	case "M":
		return M, nil
	case "L":
		return L, nil
	case "XL":
		return XL, nil
	}
	return Undefined, fmt.Errorf("unknown size: %q", text)
}
