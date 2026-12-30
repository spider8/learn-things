package main

import "testing"

// Inteiros e decimais
func TestNumeros(t *testing.T) {
	confira(t, "ParaTexto(42)", ParaTexto(42), "42")
	confira(t, "ParaTexto(2.5)", ParaTexto(2.5), "2.50")
}

// Verdadeiro e falso em português
func TestBooleanos(t *testing.T) {
	confira(t, "ParaTexto(true)", ParaTexto(true), "sim")
	confira(t, "ParaTexto(false)", ParaTexto(false), "não")
}

// Texto aparece como está
func TestTexto(t *testing.T) {
	confira(t, `ParaTexto("pão")`, ParaTexto("pão"), "pão")
}

// Uma interface sem nada dentro
func TestNil(t *testing.T) {
	confira(t, "ParaTexto(nil)", ParaTexto(nil), "vazio")
}

// Outros tipos, inclusive outros inteiros
func TestOutros(t *testing.T) {
	confira(t, "ParaTexto(int64(7))", ParaTexto(int64(7)), "?")
	confira(t, "ParaTexto('a')", ParaTexto('a'), "?")
	confira(t, "ParaTexto(float32(2.5))", ParaTexto(float32(2.5)), "?")
}
