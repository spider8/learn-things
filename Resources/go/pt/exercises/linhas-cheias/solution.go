package main

import (
	"bufio"
	"io"
	"strings"
)

func LinhasCheias(r io.Reader) (int, error) {
	s := bufio.NewScanner(r)
	total := 0
	for s.Scan() {
		if strings.TrimSpace(s.Text()) != "" {
			total++
		}
	}
	return total, s.Err()
}
