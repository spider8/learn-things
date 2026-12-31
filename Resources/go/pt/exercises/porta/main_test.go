package main

import (
	"errors"
	"strconv"
	"testing"
)

// Uma porta válida
func TestValid(t *testing.T) {
	n, err := ReadPort("8080")
	check(t, `a porta de ReadPort("8080")`, n, 8080)
	check(t, `o erro de ReadPort("8080") é nil`, err == nil, true)
}

// Texto que não é número: a mensagem tem o prefixo
func TestMessage(t *testing.T) {
	_, err := ReadPort("http")
	check(t, `o erro de ReadPort("http") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), `porta: strconv.Atoi: parsing "http": invalid syntax`)
	}
}

// O erro do Atoi continua lá dentro
func TestWrapped(t *testing.T) {
	_, err := ReadPort("http")
	check(t, `errors.Is(err, strconv.ErrSyntax)`, errors.Is(err, strconv.ErrSyntax), true)
}

// Fora de 1 a 65535
func TestOutOfRange(t *testing.T) {
	_, err := ReadPort("70000")
	check(t, `errors.Is(err, ErrOutOfRange) para "70000"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("0")
	check(t, `errors.Is(err, ErrOutOfRange) para "0"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("-1")
	check(t, `errors.Is(err, ErrOutOfRange) para "-1"`, errors.Is(err, ErrOutOfRange), true)
	_, err = ReadPort("65536")
	check(t, `errors.Is(err, ErrOutOfRange) para "65536"`, errors.Is(err, ErrOutOfRange), true)
}

// As bordas valem
func TestEdges(t *testing.T) {
	n, err := ReadPort("1")
	check(t, `ReadPort("1")`, n, 1)
	check(t, `o erro de ReadPort("1") é nil`, err == nil, true)
	n, err = ReadPort("65535")
	check(t, `ReadPort("65535")`, n, 65535)
	check(t, `o erro de ReadPort("65535") é nil`, err == nil, true)
}

// Um número que nem cabe num int
func TestHuge(t *testing.T) {
	_, err := ReadPort("99999999999999999999")
	check(t, `errors.Is(err, strconv.ErrRange) para "99999999999999999999"`, errors.Is(err, strconv.ErrRange), true)
}
