package main

import (
	"errors"
	"testing"
)

// Uma senha boa entra
func TestGood(t *testing.T) {
	check(t, `LogIn("abacaxi-azul") == nil`, LogIn("abacaxi-azul") == nil, true)
}

// Oito letras bastam
func TestEight(t *testing.T) {
	check(t, `LogIn("12345678") == nil`, LogIn("12345678") == nil, true)
}

// Uma senha curta é recusada
func TestShort(t *testing.T) {
	err := LogIn("abc")
	check(t, `o erro de LogIn("abc") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), "senha recusada: curta demais")
	}
}

// O erro continua sendo um *PasswordError
func TestType(t *testing.T) {
	var rejected *PasswordError
	check(t, "errors.As acha o *PasswordError", errors.As(LogIn("abc"), &rejected), true)
}

// Sete letras ainda são poucas
func TestSeven(t *testing.T) {
	check(t, `LogIn("1234567") == nil`, LogIn("1234567") == nil, false)
}
