package main

import "io"

func Tamanho(r io.Reader) (int, error) {
	b := make([]byte, 8)
	var tudo []byte
	for {
		n, err := r.Read(b)
		tudo = append(tudo, b[:n]...)
		if err == io.EOF {
			return len(tudo), nil
		}
		if err != nil {
			return len(tudo), err
		}
	}
}
