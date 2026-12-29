package main

import (
	"io"
	"strings"
	"testing"
)

// A largura de uma linha
func TestLargura(t *testing.T) {
	confira(t, `Largura("cha", 4.5)`, Largura("cha", 4.5), 12)
	confira(t, `Largura("pão", 10)`, Largura("pão", 10), 14)
}

// Duas escritas somam
func TestSoma(t *testing.T) {
	var m Medidor
	m.Write([]byte("abc"))
	m.Write([]byte("de"))
	confira(t, "os bytes", m.Bytes, 5)
}

// O io.Copy também aceita o Medidor
func TestCopia(t *testing.T) {
	var m Medidor
	n, err := io.Copy(&m, strings.NewReader(strings.Repeat("a", 1000)))
	confira(t, "o que o io.Copy diz ter copiado", n, int64(1000))
	confira(t, "o io.Copy terminou sem erro", err == nil, true)
	confira(t, "os bytes", m.Bytes, 1000)
}
