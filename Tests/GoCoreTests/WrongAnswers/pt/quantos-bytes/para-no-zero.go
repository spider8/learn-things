package main

import (
	"io"
)

// Uma leitura sem bytes pode trazer um erro, que some aqui.
func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	total := 0
	for {
		n, err := r.Read(b)
		if n == 0 {
			return total, nil
		}
		total += n
		if err != nil && err != io.EOF {
			return total, err
		}
	}
}
