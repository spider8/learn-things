package main

import "io"

func Tamanho(r io.Reader) (int, error) {
	b, err := io.ReadAll(r)
	return len(b), err
}
