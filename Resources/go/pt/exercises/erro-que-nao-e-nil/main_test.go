package main

import (
	"errors"
	"testing"
)

// Uma senha boa entra
func TestBoa(t *testing.T) {
	confira(t, `Entrar("abacaxi-azul") == nil`, Entrar("abacaxi-azul") == nil, true)
}

// Oito letras bastam
func TestOito(t *testing.T) {
	confira(t, `Entrar("12345678") == nil`, Entrar("12345678") == nil, true)
}

// Uma senha curta é recusada
func TestCurta(t *testing.T) {
	err := Entrar("abc")
	confira(t, `o erro de Entrar("abc") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), "senha recusada: curta demais")
	}
}

// O erro continua sendo um *ErroDeSenha
func TestTipo(t *testing.T) {
	var recusa *ErroDeSenha
	confira(t, "errors.As acha o *ErroDeSenha", errors.As(Entrar("abc"), &recusa), true)
}

// Sete letras ainda são poucas
func TestSete(t *testing.T) {
	confira(t, `Entrar("1234567") == nil`, Entrar("1234567") == nil, false)
}
