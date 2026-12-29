package main

import "fmt"

// Proteger roda f e transforma um pânico dela em erro.
func Proteger(f func()) (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("pânico: %v", r)
		}
	}()
	f()
	return nil
}
