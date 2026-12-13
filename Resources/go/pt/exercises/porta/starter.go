package main

import "errors"

// ErrForaDoIntervalo é o erro de uma porta que não está entre 1 e 65535.
var ErrForaDoIntervalo = errors.New("porta fora do intervalo")

// LerPorta converte o texto no número de uma porta.
func LerPorta(texto string) (int, error) {
	return 0, nil
}
