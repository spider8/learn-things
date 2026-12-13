package main

import "errors"

// Checks after dividing: the panic comes first.
func Divide(a, b int) (int, error) {
	n := a / b
	if b == 0 {
		return 0, errors.New("division by zero")
	}
	return n, nil
}
