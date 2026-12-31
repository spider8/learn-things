package main

import (
	"errors"
	"io"
	"strings"
	"testing"
)

type down struct{}

func (down) Read(p []byte) (int, error) { return 0, errors.New("a rede caiu") }

func text(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

func count(t *testing.T, r io.Reader, lines int, failure string) {
	t.Helper()
	n, err := FullLines(r)
	check(t, "as linhas", n, lines)
	check(t, "o erro", text(err), failure)
}

// Três linhas com texto
func TestLines(t *testing.T) { count(t, strings.NewReader("pão\ncafé\nleite\n"), 3, "nil") }

// Linhas vazias no meio
func TestEmpty(t *testing.T) { count(t, strings.NewReader("pão\n\n\nleite"), 2, "nil") }

// Uma linha só com espaços
func TestSpaces(t *testing.T) { count(t, strings.NewReader("pão\n   \nleite"), 2, "nil") }

// A leitura falha depois de duas linhas
func TestFailure(t *testing.T) {
	count(t, io.MultiReader(strings.NewReader("pão\ncafé\n"), down{}), 2, "a rede caiu")
}
