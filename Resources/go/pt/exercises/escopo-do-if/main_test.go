package main

import "testing"

// O dobro passa de 100
func TestHigh(t *testing.T) {
	check(t, "Band(70)", Band(70), "alta 140")
}

// O dobro fica abaixo de 100
func TestNormal(t *testing.T) {
	check(t, "Band(30)", Band(30), "normal 60")
}

// Exatamente 100 não passa
func TestEdge(t *testing.T) {
	check(t, "Band(50)", Band(50), "normal 100")
}
