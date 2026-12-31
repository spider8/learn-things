package main

import "testing"

func message(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// Uma função que termina bem
func TestRight(t *testing.T) {
	ran := false
	err := Protect(func() { ran = true })
	check(t, "a função rodou", ran, true)
	check(t, "o erro", message(err), "nil")
}

// Um pânico com texto
func TestString(t *testing.T) {
	check(t, `o erro de panic("sem tinta")`, message(Protect(func() { panic("sem tinta") })), "pânico: sem tinta")
}

// Um pânico com número
func TestNumber(t *testing.T) {
	check(t, "o erro de panic(42)", message(Protect(func() { panic(42) })), "pânico: 42")
}

// Um pânico do próprio Go
func TestDivision(t *testing.T) {
	zero := 0
	check(t, "o erro de uma divisão por zero", message(Protect(func() { _ = 10 / zero })), "pânico: runtime error: integer divide by zero")
}
