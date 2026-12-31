package main

import "testing"

// Um número válido
func TestValid(t *testing.T) {
	n, err := Age("34")
	check(t, `o número de Age("34")`, n, 34)
	check(t, `o erro de Age("34") é nil`, err == nil, true)
}

// Um texto que não é número devolve o erro
func TestInvalid(t *testing.T) {
	_, err := Age("trinta")
	check(t, `o erro de Age("trinta") existe`, err != nil, true)
}
