package main

import "testing"

// Saúda a Ana
func TestAna(t *testing.T) {
	check(t, `Greeting("Ana")`, Greeting("Ana"), "Olá, Ana!")
}

// Funciona com qualquer nome
func TestAnotherName(t *testing.T) {
	check(t, `Greeting("Gopher")`, Greeting("Gopher"), "Olá, Gopher!")
}

// Nome vazio ainda tem vírgula e exclamação
func TestEmpty(t *testing.T) {
	check(t, `Greeting("")`, Greeting(""), "Olá, !")
}
