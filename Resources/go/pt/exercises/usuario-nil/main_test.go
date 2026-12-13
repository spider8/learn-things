package main

import "testing"

// Com login
func TestComLogin(t *testing.T) {
	confira(t, `Saudacao(&Usuario{Nome: "Rita"})`, Saudacao(&Usuario{Nome: "Rita"}), "Olá, Rita!")
}

// Sem login
func TestNil(t *testing.T) {
	confira(t, "Saudacao(nil)", Saudacao(nil), "Olá, visitante!")
}

// Nome vazio
func TestNomeVazio(t *testing.T) {
	confira(t, "Saudacao(&Usuario{})", Saudacao(&Usuario{}), "Olá, visitante!")
}
