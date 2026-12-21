package main

import (
	"errors"
	"fmt"
	"strconv"
)

// ErrOutOfRange is the error for a port that isn't between 1 and 65535.
var ErrOutOfRange = errors.New("port out of range")

// ReadPort converts the text into a port number.
func ReadPort(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("port: %w", err)
	}
	if n == 0 || n > 65535 {
		return 0, ErrOutOfRange
	}
	return n, nil
}
