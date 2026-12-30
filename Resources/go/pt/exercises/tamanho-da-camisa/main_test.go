package main

import "testing"

// Os tamanhos como vêm
func TestExatos(t *testing.T) {
	for texto, quero := range map[string]Tamanho{"P": P, "M": M, "G": G, "GG": GG} {
		obtido, err := LerTamanho(texto)
		confira(t, "LerTamanho(\""+texto+"\")", obtido, quero)
		confira(t, "o erro de LerTamanho(\""+texto+"\") é nil", err == nil, true)
	}
}

// Minúsculas e espaços
func TestNormaliza(t *testing.T) {
	obtido, err := LerTamanho("  gg ")
	confira(t, `LerTamanho("  gg ")`, obtido, GG)
	confira(t, `o erro de LerTamanho("  gg ") é nil`, err == nil, true)
}

// Um tamanho que não existe
func TestDesconhecido(t *testing.T) {
	obtido, err := LerTamanho("XG")
	confira(t, `LerTamanho("XG")`, obtido, Indefinido)
	confira(t, `o erro de LerTamanho("XG") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), `tamanho desconhecido: "XG"`)
	}
}

// A mensagem traz o texto como veio
func TestMensagemOriginal(t *testing.T) {
	_, err := LerTamanho(" xg ")
	confira(t, `o erro de LerTamanho(" xg ") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), `tamanho desconhecido: " xg "`)
	}
}

// Texto vazio
func TestVazio(t *testing.T) {
	_, err := LerTamanho("")
	confira(t, `o erro de LerTamanho("") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), `tamanho desconhecido: ""`)
	}
}

// Um espaço no meio não é um espaço na ponta
func TestEspacoNoMeio(t *testing.T) {
	obtido, err := LerTamanho("G G")
	confira(t, `LerTamanho("G G")`, obtido, Indefinido)
	confira(t, `o erro de LerTamanho("G G") existe`, err != nil, true)
}
