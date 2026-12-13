package main

import (
	"errors"
	"strings"
)

var ErrOutOfStock = errors.New("out of stock")

// Compares by the message: accepts another error with the same text and breaks with nil.
func CanRetry(err error) bool {
	return strings.HasSuffix(err.Error(), "out of stock")
}
