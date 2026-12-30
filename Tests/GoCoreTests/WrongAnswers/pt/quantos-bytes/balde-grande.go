package main

import "io"

func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 4096)
	total := 0
	for {
		n, err := r.Read(b)
		total += n
		if err == io.EOF {
			return total, nil
		}
		if err != nil {
			return total, err
		}
	}
}
