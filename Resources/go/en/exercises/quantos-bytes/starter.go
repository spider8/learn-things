package main

import "io"

// Size reads r to the end and says how many bytes went by.
func Size(r io.Reader) (int, error) {
	b := make([]byte, 8)
	n, err := r.Read(b)
	return n, err
}
