package main

import (
	"io"
	"strings"
	"testing"
)

// The width of a line
func TestWidth(t *testing.T) {
	check(t, `Width("tea", 4.5)`, Width("tea", 4.5), 11)
	check(t, `Width("café", 10)`, Width("café", 10), 14)
}

// Two writes add up
func TestSum(t *testing.T) {
	var m Meter
	m.Write([]byte("abc"))
	m.Write([]byte("de"))
	check(t, "the bytes", m.Bytes, 5)
}

// io.Copy accepts the Meter too
func TestCopy(t *testing.T) {
	var m Meter
	n, err := io.Copy(&m, strings.NewReader(strings.Repeat("a", 1000)))
	check(t, "what io.Copy says it copied", n, int64(1000))
	check(t, "io.Copy finished without an error", err == nil, true)
	check(t, "the bytes", m.Bytes, 1000)
}
