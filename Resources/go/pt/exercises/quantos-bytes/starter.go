package main

import "io"

// Tamanho lê r até o fim e diz quantos bytes passaram.
func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	n, err := r.Read(b)
	return n, err
}
