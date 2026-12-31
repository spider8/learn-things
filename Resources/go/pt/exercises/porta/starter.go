package main

import "errors"

// ErrOutOfRange é o erro de uma porta que não está entre 1 e 65535.
var ErrOutOfRange = errors.New("porta fora do intervalo")

// ReadPort converte o texto no número de uma porta.
func ReadPort(text string) (int, error) {
	return 0, nil
}
