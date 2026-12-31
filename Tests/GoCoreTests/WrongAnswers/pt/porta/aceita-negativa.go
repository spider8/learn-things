package main

import (
	"errors"
	"fmt"
	"strconv"
)

// ErrOutOfRange é o erro de uma porta que não está entre 1 e 65535.
var ErrOutOfRange = errors.New("porta fora do intervalo")

// ReadPort converte o texto no número de uma porta.
func ReadPort(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("porta: %w", err)
	}
	if n == 0 || n > 65535 {
		return 0, ErrOutOfRange
	}
	return n, nil
}
