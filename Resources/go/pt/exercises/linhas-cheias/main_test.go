package main

import (
	"errors"
	"io"
	"strings"
	"testing"
)

type cai struct{}

func (cai) Read(p []byte) (int, error) { return 0, errors.New("a rede caiu") }

func texto(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

func conte(t *testing.T, r io.Reader, linhas int, erro string) {
	t.Helper()
	n, err := LinhasCheias(r)
	confira(t, "as linhas", n, linhas)
	confira(t, "o erro", texto(err), erro)
}

// Três linhas com texto
func TestLinhas(t *testing.T) { conte(t, strings.NewReader("pão\ncafé\nleite\n"), 3, "nil") }

// Linhas vazias no meio
func TestVazias(t *testing.T) { conte(t, strings.NewReader("pão\n\n\nleite"), 2, "nil") }

// Uma linha só com espaços
func TestEspacos(t *testing.T) { conte(t, strings.NewReader("pão\n   \nleite"), 2, "nil") }

// A leitura falha depois de duas linhas
func TestFalha(t *testing.T) {
	conte(t, io.MultiReader(strings.NewReader("pão\ncafé\n"), cai{}), 2, "a rede caiu")
}
