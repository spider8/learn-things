package main

import "testing"

// Sem acentos
func TestSimples(t *testing.T) {
	confira(t, `Inverte("gopher")`, Inverte("gopher"), "rehpog")
}

// As letras acentuadas continuam inteiras
func TestAcentos(t *testing.T) {
	confira(t, `Inverte("ação")`, Inverte("ação"), "oãça")
}

// Espaços e emojis também são runas
func TestEmoji(t *testing.T) {
	confira(t, `Inverte("oi 🐹")`, Inverte("oi 🐹"), "🐹 io")
}

// Uma letra só e texto vazio
func TestCurtos(t *testing.T) {
	confira(t, `Inverte("a")`, Inverte("a"), "a")
	confira(t, `Inverte("")`, Inverte(""), "")
}
