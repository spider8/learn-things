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

// A complete card
func TestComplete(t *testing.T) {
	b, failure := read(t, `{"title": "Dune", "page_count": 412}`)
	check(t, "the error", failure, "nil")
	check(t, "the title", b.Title, "Dune")
	check(t, "the pages", b.Pages, 412)
}

// A card without the pages and with an extra key
func TestNoPages(t *testing.T) {
	b, failure := read(t, `{"title": "Dune", "publisher": "Ace"}`)
	check(t, "the error", failure, "nil")
	check(t, "the title", b.Title, "Dune")
	check(t, "the pages", b.Pages, 0)
}

// A card without a title
func TestNoTitle(t *testing.T) {
	_, failure := read(t, `{"page_count": 412}`)
	check(t, "the error", failure, "book without a title")
}

// A value of the wrong type
func TestWrongType(t *testing.T) {
	b, failure := read(t, `{"title": "Dune", "page_count": "many"}`)
	check(t, "it returned an error", failure != "nil", true)
	check(t, "the book", b, Book{})
}

// A JSON without the colon
func TestColon(t *testing.T) {
	_, failure := read(t, `{"title" "Dune"}`)
	check(t, "the encoding/json error arrived: "+failure, strings.Contains(failure, "invalid character"), true)
}
