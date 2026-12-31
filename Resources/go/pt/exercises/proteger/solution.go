package main

import "fmt"

// Protect roda f e transforma um pânico dela em erro.
func Protect(f func()) (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("pânico: %v", r)
		}
	}()
	f()
	return nil
}
