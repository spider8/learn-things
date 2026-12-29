package main

import (
	"runtime"
	"testing"
)

// Os primeiros bytes
func TestPrimeiros(t *testing.T) {
	confira(t, "Cabecalho", string(Cabecalho([]byte("GIF89a e o resto"), 6)), "GIF89a")
}

// Um arquivo menor que o cabeçalho
func TestCurto(t *testing.T) {
	confira(t, "Cabecalho de um arquivo curto", string(Cabecalho([]byte("oi"), 6)), "oi")
	confira(t, "tamanho, com o arquivo vazio", len(Cabecalho(nil, 6)), 0)
}

// Cinquenta cabeçalhos guardados não seguram cinquenta arquivos
func TestMemoria(t *testing.T) {
	vivo := func() int {
		runtime.GC()
		var m runtime.MemStats
		runtime.ReadMemStats(&m)
		return int(m.HeapAlloc >> 20)
	}
	antes := vivo()
	var guardados [][]byte
	for range 50 {
		guardados = append(guardados, Cabecalho(make([]byte, 1<<20), 16))
	}
	seguros := vivo() - antes
	runtime.KeepAlive(guardados)
	confira(t, "ficaram menos de 5 MB vivos", seguros < 5, true)
}
