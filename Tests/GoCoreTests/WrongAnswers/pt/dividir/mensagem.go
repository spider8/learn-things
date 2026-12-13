package main

import "errors"

// Mensagem diferente da pedida.
func Dividir(a, b int) (int, error) {
	if b == 0 {
		return 0, errors.New("não dá para dividir por zero")
	}
	return a / b, nil
}
