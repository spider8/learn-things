package main

import (
	"errors"
	"fmt"
	"strconv"
)

var ErrForaDoIntervalo = errors.New("porta fora do intervalo")

// Aceita a porta zero.
func LerPorta(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return 0, fmt.Errorf("porta: %w", err)
	}
	if n < 0 || n > 65535 {
		return 0, ErrForaDoIntervalo
	}
	return n, nil
}
