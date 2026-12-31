package main

import (
	"io"
	"strings"
	"testing"
)

// A largura de uma linha
func TestWidth(t *testing.T) {
	check(t, `Width("cha", 4.5)`, Width("cha", 4.5), 12)
	check(t, `Width("pão", 10)`, Width("pão", 10), 14)
}

// Duas escritas somam
func TestSum(t *testing.T) {
	var m Meter
	m.Write([]byte("abc"))
	m.Write([]byte("de"))
	check(t, "os bytes", m.Bytes, 5)
}

// O io.Copy também aceita o Meter
func TestCopy(t *testing.T) {
	var m Meter
	n, err := io.Copy(&m, strings.NewReader(strings.Repeat("a", 1000)))
	check(t, "o que o io.Copy diz ter copiado", n, int64(1000))
	check(t, "o io.Copy terminou sem erro", err == nil, true)
	check(t, "os bytes", m.Bytes, 1000)
}
