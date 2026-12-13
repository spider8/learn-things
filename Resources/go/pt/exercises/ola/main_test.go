package main

import "testing"

// Saúda a Ana
func TestAna(t *testing.T) {
	confira(t, `Saudacao("Ana")`, Saudacao("Ana"), "Olá, Ana!")
}

// Funciona com qualquer nome
func TestOutroNome(t *testing.T) {
	confira(t, `Saudacao("Gopher")`, Saudacao("Gopher"), "Olá, Gopher!")
}

// Nome vazio ainda tem vírgula e exclamação
func TestVazio(t *testing.T) {
	confira(t, `Saudacao("")`, Saudacao(""), "Olá, !")
}
