package main

import (
	"io"
)

// The loop ends at the read without bytes, with its error forgotten.
func Size(r io.Reader) (int, error) {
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
