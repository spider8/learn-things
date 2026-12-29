package main

import (
	"errors"
	"io"
	"strings"
	"testing"
)

// bitByBit delivers one piece per read and, with the last one, the given error.
type bitByBit struct {
	pieces []string
	end    error
}

func (b *bitByBit) Read(p []byte) (int, error) {
	if len(b.pieces) == 0 {
		return 0, b.end
	}
	n := copy(p, b.pieces[0])
	b.pieces[0] = b.pieces[0][n:]
	if b.pieces[0] == "" {
		b.pieces = b.pieces[1:]
	}
	if len(b.pieces) == 0 {
		return n, b.end
	}
	return n, nil
}

func text(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// A text that fits in a few reads
func TestText(t *testing.T) {
	n, err := Size(strings.NewReader("a text of twenty-eight bytes"))
	check(t, "the size", n, 28)
	check(t, "the error", text(err), "nil")
}

// An empty source
func TestEmpty(t *testing.T) {
	n, err := Size(strings.NewReader(""))
	check(t, "the size", n, 0)
	check(t, "the error", text(err), "nil")
}

// The last bytes arrive together with io.EOF
func TestTogetherWithTheEnd(t *testing.T) {
	n, err := Size(&bitByBit{[]string{"abc", "de"}, io.EOF})
	check(t, "the size", n, 5)
	check(t, "the error", text(err), "nil")
}

// The network goes down halfway
func TestFailure(t *testing.T) {
	n, err := Size(&bitByBit{[]string{"abc", "de"}, errors.New("the network is down")})
	check(t, "the size up to the failure", n, 5)
	check(t, "the error", text(err), "the network is down")
}
