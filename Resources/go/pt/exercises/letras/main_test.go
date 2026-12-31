package main

import "testing"

// Sem acento, letras e bytes coincidem
func TestNoAccents(t *testing.T) {
	check(t, `Letters("gopher")`, Letters("gopher"), 6)
}

// Letras acentuadas contam uma vez
func TestAccents(t *testing.T) {
	check(t, `Letters("ação")`, Letters("ação"), 4)
}

// Um emoji é uma runa só
func TestEmoji(t *testing.T) {
	check(t, `Letters("oi 🐹")`, Letters("oi 🐹"), 4)
}

// Texto vazio
func TestEmpty(t *testing.T) {
	check(t, `Letters("")`, Letters(""), 0)
}
