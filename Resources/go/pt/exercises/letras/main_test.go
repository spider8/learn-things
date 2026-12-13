package main

import "testing"

// Sem acento, letras e bytes coincidem
func TestSemAcento(t *testing.T) {
	confira(t, `Letras("gopher")`, Letras("gopher"), 6)
}

// Letras acentuadas contam uma vez
func TestAcentos(t *testing.T) {
	confira(t, `Letras("ação")`, Letras("ação"), 4)
}

// Um emoji é uma runa só
func TestEmoji(t *testing.T) {
	confira(t, `Letras("oi 🐹")`, Letras("oi 🐹"), 4)
}

// Texto vazio
func TestVazio(t *testing.T) {
	confira(t, `Letras("")`, Letras(""), 0)
}
