package main

import (
	"errors"
	"fmt"
	"strconv"
)

var ErrOutOfRange = errors.New("porta fora do intervalo")

// Aceita a porta zero.
func ReadPort(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("porta: %w", err)
	}
	if n < 0 || n > 65535 {
		return 0, ErrOutOfRange
	}
	return n, nil
}
