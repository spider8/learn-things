package main

import (
	"errors"
	"fmt"
	"strconv"
)

var ErrOutOfRange = errors.New("porta fora do intervalo")

// %v no lugar de %w: a mensagem é a mesma, mas o erro original se perde.
func ReadPort(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("porta: %v", err)
	}
	if n < 1 || n > 65535 {
		return 0, ErrOutOfRange
	}
	return n, nil
}
