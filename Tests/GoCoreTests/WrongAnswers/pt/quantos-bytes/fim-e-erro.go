package main

import "io"

func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	total := 0
	for {
		n, err := r.Read(b)
		total += n
		if err != nil {
			return total, err
		}
	}
}
