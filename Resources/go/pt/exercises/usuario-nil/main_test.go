package main

import "testing"

// Com login
func TestLoggedIn(t *testing.T) {
	check(t, `Greeting(&User{Name: "Rita"})`, Greeting(&User{Name: "Rita"}), "Olá, Rita!")
}

// Sem login
func TestNil(t *testing.T) {
	check(t, "Greeting(nil)", Greeting(nil), "Olá, visitante!")
}

// Nome vazio
func TestEmptyName(t *testing.T) {
	check(t, "Greeting(&User{})", Greeting(&User{}), "Olá, visitante!")
}
