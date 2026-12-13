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

var sizes = map[string]Size{"S": S, "M": M, "L": L, "XL": XL}

// Doesn't trim spaces or convert to uppercase.
func ParseSize(text string) (Size, error) {
	s, ok := sizes[text]
	if !ok {
		return Undefined, fmt.Errorf("unknown size: %q", text)
	}
	return s, nil
}
