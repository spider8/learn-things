package main

import "testing"

// Inteiros e decimais
func TestNumbers(t *testing.T) {
	check(t, "ToText(42)", ToText(42), "42")
	check(t, "ToText(2.5)", ToText(2.5), "2.50")
}

// Verdadeiro e falso em português
func TestBooleans(t *testing.T) {
	check(t, "ToText(true)", ToText(true), "sim")
	check(t, "ToText(false)", ToText(false), "não")
}

// Texto aparece como está
func TestText(t *testing.T) {
	check(t, `ToText("pão")`, ToText("pão"), "pão")
}

// Uma interface sem nada dentro
func TestNil(t *testing.T) {
	check(t, "ToText(nil)", ToText(nil), "vazio")
}

// Outros tipos, inclusive outros inteiros
func TestOthers(t *testing.T) {
	check(t, "ToText(int64(7))", ToText(int64(7)), "?")
	check(t, "ToText('a')", ToText('a'), "?")
	check(t, "ToText(float32(2.5))", ToText(float32(2.5)), "?")
}
