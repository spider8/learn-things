package main

import (
	"errors"
	"io"
	"runtime"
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

// The network goes down in a read that brings no bytes
func TestFailureWithoutBytes(t *testing.T) {
	n, err := Size(io.MultiReader(strings.NewReader("abc"), &bitByBit{end: errors.New("the network is down")}))
	check(t, "the size up to the failure", n, 3)
	check(t, "the error that came with 0 bytes", text(err), "the network is down")
}

// notesTheBucket passes the read along and keeps the size of the largest bucket it was given.
type notesTheBucket struct {
	source  io.Reader
	largest int
}

func (b *notesTheBucket) Read(p []byte) (int, error) {
	b.largest = max(b.largest, len(p))
	return b.source.Read(p)
}

// Each read uses an 8-byte bucket
func TestBucket(t *testing.T) {
	source := &notesTheBucket{source: strings.NewReader(strings.Repeat("a", 1000))}
	n, _ := Size(source)
	check(t, "the size", n, 1000)
	check(t, "the largest bucket, in bytes", source.largest, 8)
}

// One megabyte goes by without being kept
func TestKeepsNothing(t *testing.T) {
	source := strings.NewReader(strings.Repeat("a", 1<<20))
	var before, after runtime.MemStats
	runtime.ReadMemStats(&before)
	Size(source)
	runtime.ReadMemStats(&after)
	check(t, "the memory requested stayed under half a megabyte", after.TotalAlloc-before.TotalAlloc < 1<<19, true)
}
