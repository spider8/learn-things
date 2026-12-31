package main

import (
	"bufio"
	"io"
)

func FullLines(r io.Reader) (int, error) {
	s := bufio.NewScanner(r)
	total := 0
	for s.Scan() {
		if s.Text() != "" {
			total++
		}
	}
	return total, s.Err()
}
