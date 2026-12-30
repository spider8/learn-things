package main

import (
	"io"
)

// O laço acaba na leitura sem bytes, com o erro dela esquecido.
func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	total := 0
	for n, err := r.Read(b); n > 0; n, err = r.Read(b) {
		total += n
		if err == io.EOF {
			return total, nil
		}
		if err != nil {
			return total, err
		}
	}
	return total, nil
}
