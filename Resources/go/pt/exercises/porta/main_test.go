package main

import (
	"errors"
	"strconv"
	"testing"
)

// Uma porta válida
func TestValida(t *testing.T) {
	n, err := LerPorta("8080")
	confira(t, `a porta de LerPorta("8080")`, n, 8080)
	confira(t, `o erro de LerPorta("8080") é nil`, err == nil, true)
}

// Texto que não é número: a mensagem tem o prefixo
func TestMensagem(t *testing.T) {
	_, err := LerPorta("http")
	confira(t, `o erro de LerPorta("http") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), `porta: strconv.Atoi: parsing "http": invalid syntax`)
	}
}

// O erro do Atoi continua lá dentro
func TestEmbrulhado(t *testing.T) {
	_, err := LerPorta("http")
	confira(t, `errors.Is(err, strconv.ErrSyntax)`, errors.Is(err, strconv.ErrSyntax), true)
}

// Fora de 1 a 65535
func TestForaDoIntervalo(t *testing.T) {
	_, err := LerPorta("70000")
	confira(t, `errors.Is(err, ErrForaDoIntervalo) para "70000"`, errors.Is(err, ErrForaDoIntervalo), true)
	_, err = LerPorta("0")
	confira(t, `errors.Is(err, ErrForaDoIntervalo) para "0"`, errors.Is(err, ErrForaDoIntervalo), true)
	_, err = LerPorta("-1")
	confira(t, `errors.Is(err, ErrForaDoIntervalo) para "-1"`, errors.Is(err, ErrForaDoIntervalo), true)
	_, err = LerPorta("65536")
	confira(t, `errors.Is(err, ErrForaDoIntervalo) para "65536"`, errors.Is(err, ErrForaDoIntervalo), true)
}

// As bordas valem
func TestBordas(t *testing.T) {
	n, err := LerPorta("1")
	confira(t, `LerPorta("1")`, n, 1)
	confira(t, `o erro de LerPorta("1") é nil`, err == nil, true)
	n, err = LerPorta("65535")
	confira(t, `LerPorta("65535")`, n, 65535)
	confira(t, `o erro de LerPorta("65535") é nil`, err == nil, true)
}

// Um número que nem cabe num int
func TestGigante(t *testing.T) {
	_, err := LerPorta("99999999999999999999")
	confira(t, `errors.Is(err, strconv.ErrRange) para "99999999999999999999"`, errors.Is(err, strconv.ErrRange), true)
}
