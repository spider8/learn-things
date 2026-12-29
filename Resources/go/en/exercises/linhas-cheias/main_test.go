package main

import (
	"errors"
	"io"
	"strings"
	"testing"
)

type down struct{}

func (down) Read(p []byte) (int, error) { return 0, errors.New("the network is down") }

func text(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

func count(t *testing.T, r io.Reader, lines int, failure string) {
	t.Helper()
	n, err := FullLines(r)
	check(t, "the lines", n, lines)
	check(t, "the error", text(err), failure)
}

// Three lines with text
func TestLines(t *testing.T) { count(t, strings.NewReader("bread\ncoffee\nmilk\n"), 3, "nil") }

// Empty lines in the middle
func TestEmpty(t *testing.T) { count(t, strings.NewReader("bread\n\n\nmilk"), 2, "nil") }

// A line with only spaces
func TestSpaces(t *testing.T) { count(t, strings.NewReader("bread\n   \nmilk"), 2, "nil") }

// Reading fails after two lines
func TestFailure(t *testing.T) {
	count(t, io.MultiReader(strings.NewReader("bread\ncoffee\n"), down{}), 2, "the network is down")
}
