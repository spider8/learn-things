package main

import (
	"runtime"
	"testing"
)

// The first bytes
func TestFirst(t *testing.T) {
	check(t, "Header", string(Header([]byte("GIF89a and the rest"), 6)), "GIF89a")
}

// A file shorter than the header
func TestShort(t *testing.T) {
	check(t, "Header of a short file", string(Header([]byte("hi"), 6)), "hi")
	check(t, "length, with an empty file", len(Header(nil, 6)), 0)
}

// Keeping fifty headers doesn't hold on to fifty files
func TestMemory(t *testing.T) {
	live := func() int {
		runtime.GC()
		var m runtime.MemStats
		runtime.ReadMemStats(&m)
		return int(m.HeapAlloc >> 20)
	}
	before := live()
	var kept [][]byte
	for range 50 {
		kept = append(kept, Header(make([]byte, 1<<20), 16))
	}
	held := live() - before
	runtime.KeepAlive(kept)
	check(t, "less than 5 MB stayed live", held < 5, true)
}
