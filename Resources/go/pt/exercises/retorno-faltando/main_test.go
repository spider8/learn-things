package main

import "testing"

// Um número válido
func TestValido(t *testing.T) {
	n, err := Idade("34")
	confira(t, `o número de Idade("34")`, n, 34)
	confira(t, `o erro de Idade("34") é nil`, err == nil, true)
}

// Um texto que não é número devolve o erro
func TestInvalido(t *testing.T) {
	_, err := Idade("trinta")
	confira(t, `o erro de Idade("trinta") existe`, err != nil, true)
}
