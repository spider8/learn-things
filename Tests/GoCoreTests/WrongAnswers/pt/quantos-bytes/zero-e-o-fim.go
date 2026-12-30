package main

import (
	"io"
)

// Trata a leitura sem bytes como o fim, antes de olhar o erro.
func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	total := 0
	for {
		n, err := r.Read(b)
		total += n
		if n == 0 || err == io.EOF {
			return total, nil
		}
		if err != nil {
			return total, err
		}
	}
}
