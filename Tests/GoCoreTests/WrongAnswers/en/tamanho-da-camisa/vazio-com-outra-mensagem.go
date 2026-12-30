package main

import (
	"errors"
	"fmt"
	"strings"
)

// Size is the size of a shirt. The zero value is Undefined.
type Size int

const (
	Undefined Size = iota
	S
	M
	L
	XL
)

var sizes = map[string]Size{"S": S, "M": M, "L": L, "XL": XL}

// ParseSize converts the text from a form into a Size.
func ParseSize(text string) (Size, error) {
	if text == "" {
		return Undefined, errors.New("empty size")
	}
	s, ok := sizes[strings.ToUpper(strings.TrimSpace(text))]
	if !ok {
		return Undefined, fmt.Errorf("unknown size: %q", text)
	}
	return s, nil
}
