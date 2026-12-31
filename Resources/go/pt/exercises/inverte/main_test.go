package main

import "testing"

// Sem acentos
func TestSimple(t *testing.T) {
	check(t, `Reverse("gopher")`, Reverse("gopher"), "rehpog")
}

// As letras acentuadas continuam inteiras
func TestAccents(t *testing.T) {
	check(t, `Reverse("ação")`, Reverse("ação"), "oãça")
}

// Espaços e emojis também são runas
func TestEmoji(t *testing.T) {
	check(t, `Reverse("oi 🐹")`, Reverse("oi 🐹"), "🐹 io")
}

// Uma letra só e texto vazio
func TestShort(t *testing.T) {
	check(t, `Reverse("a")`, Reverse("a"), "a")
	check(t, `Reverse("")`, Reverse(""), "")
}
