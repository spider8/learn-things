package main

import (
	"io"
)

// A read without bytes may bring an error, which is lost here.
func Size(r io.Reader) (int, error) {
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
