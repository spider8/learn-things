package main

import (
	"bufio"
	"io"
)

func LinhasCheias(r io.Reader) (int, error) {
	s := bufio.NewScanner(r)
	total := 0
	for s.Scan() {
		if s.Text() != "" {
			total++
		}
	}
	return total, s.Err()
}
