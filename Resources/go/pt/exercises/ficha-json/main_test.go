package main

import (
	"strings"
	"testing"
)

func read(t *testing.T, card string) (Book, string) {
	t.Helper()
	b, err := ReadBook([]byte(card))
	if err == nil {
		return b, "nil"
	}
	return b, err.Error()
}

// Uma ficha completa
func TestComplete(t *testing.T) {
	b, failure := read(t, `{"title": "Duna", "page_count": 412}`)
	check(t, "o erro", failure, "nil")
	check(t, "o título", b.Title, "Duna")
	check(t, "as páginas", b.Pages, 412)
}

// Uma ficha sem as páginas e com uma chave a mais
func TestNoPages(t *testing.T) {
	b, failure := read(t, `{"title": "Duna", "publisher": "Aleph"}`)
	check(t, "o erro", failure, "nil")
	check(t, "o título", b.Title, "Duna")
	check(t, "as páginas", b.Pages, 0)
}

// Uma ficha sem título
func TestNoTitle(t *testing.T) {
	_, failure := read(t, `{"page_count": 412}`)
	check(t, "o erro", failure, "livro sem título")
}

// Um valor do tipo errado
func TestWrongType(t *testing.T) {
	b, failure := read(t, `{"title": "Duna", "page_count": "muitas"}`)
	check(t, "devolveu um erro", failure != "nil", true)
	check(t, "o livro", b, Book{})
}

// Um JSON sem os dois-pontos
func TestColon(t *testing.T) {
	_, failure := read(t, `{"titulo" "Duna"}`)
	check(t, "o erro do encoding/json chegou: "+failure, strings.Contains(failure, "invalid character"), true)
}
