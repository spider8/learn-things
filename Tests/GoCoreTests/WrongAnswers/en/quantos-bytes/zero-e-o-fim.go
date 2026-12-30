package main

import (
	"io"
)

// Takes the read without bytes for the end, before looking at the error.
func Size(r io.Reader) (int, error) {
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
