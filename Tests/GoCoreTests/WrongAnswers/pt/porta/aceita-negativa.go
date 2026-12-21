package main

import (
	"errors"
	"fmt"
	"strconv"
)

// ErrForaDoIntervalo é o erro de uma porta que não está entre 1 e 65535.
var ErrForaDoIntervalo = errors.New("porta fora do intervalo")

// LerPorta converte o texto no número de uma porta.
func LerPorta(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return 0, fmt.Errorf("porta: %w", err)
	}
	if n == 0 || n > 65535 {
		return 0, ErrForaDoIntervalo
	}
	return n, nil
}
