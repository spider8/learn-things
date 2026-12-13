package main

import "errors"

// ErrOutOfRange is the error for a port that isn't between 1 and 65535.
var ErrOutOfRange = errors.New("port out of range")

// ReadPort converts the text into a port number.
func ReadPort(text string) (int, error) {
	return 0, nil
}
