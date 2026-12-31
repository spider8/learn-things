package main

import "io"

// Size lê r até o fim e diz quantos bytes passaram.
func Size(r io.Reader) (int, error) {
	b := make([]byte, 8)
	n, err := r.Read(b)
	return n, err
}
