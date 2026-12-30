package main

import "io"

func Size(r io.Reader) (int, error) {
	b := make([]byte, 8)
	var all []byte
	for {
		n, err := r.Read(b)
		all = append(all, b[:n]...)
		if err == io.EOF {
			return len(all), nil
		}
		if err != nil {
			return len(all), err
		}
	}
}
