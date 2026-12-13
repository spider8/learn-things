package main

import (
	"errors"
	"fmt"
	"strconv"
)

var ErrForaDoIntervalo = errors.New("porta fora do intervalo")

// %v no lugar de %w: a mensagem é a mesma, mas o erro original se perde.
func LerPorta(texto string) (int, error) {
	n, err := strconv.Atoi(texto)
	if err != nil {
		return 0, fmt.Errorf("porta: %v", err)
	}
	if n < 1 || n > 65535 {
		return 0, ErrForaDoIntervalo
	}
	return n, nil
}
