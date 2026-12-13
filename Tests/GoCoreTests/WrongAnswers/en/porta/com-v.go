package main

import (
	"errors"
	"fmt"
	"strconv"
)

var ErrOutOfRange = errors.New("port out of range")

// %v instead of %w: the message is the same, but the original error is lost.
func ReadPort(text string) (int, error) {
	n, err := strconv.Atoi(text)
	if err != nil {
		return 0, fmt.Errorf("port: %v", err)
	}
	if n < 1 || n > 65535 {
		return 0, ErrOutOfRange
	}
	return n, nil
}
