package main

import (
	"runtime"
	"testing"
)

// Os primeiros bytes
func TestFirst(t *testing.T) {
	check(t, "Header", string(Header([]byte("GIF89a e o resto"), 6)), "GIF89a")
}

// Um arquivo menor que o cabeçalho
func TestShort(t *testing.T) {
	check(t, "Header de um arquivo curto", string(Header([]byte("oi"), 6)), "oi")
	check(t, "tamanho, com o arquivo vazio", len(Header(nil, 6)), 0)
}

// Cinquenta cabeçalhos guardados não seguram cinquenta arquivos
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
	check(t, "ficaram menos de 5 MB vivos", held < 5, true)
}
