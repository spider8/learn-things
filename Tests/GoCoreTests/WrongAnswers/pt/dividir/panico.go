package main

import "errors"

// Confere depois de dividir: o pânico vem antes.
func Dividir(a, b int) (int, error) {
	n := a / b
	if b == 0 {
		return 0, errors.New("divisão por zero")
	}
	return n, nil
}
