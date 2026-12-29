package main

import "testing"

func mensagem(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// Uma função que termina bem
func TestCerto(t *testing.T) {
	rodou := false
	err := Proteger(func() { rodou = true })
	confira(t, "a função rodou", rodou, true)
	confira(t, "o erro", mensagem(err), "nil")
}

// Um pânico com texto
func TestTexto(t *testing.T) {
	confira(t, `o erro de panic("sem tinta")`, mensagem(Proteger(func() { panic("sem tinta") })), "pânico: sem tinta")
}

// Um pânico com número
func TestNumero(t *testing.T) {
	confira(t, "o erro de panic(42)", mensagem(Proteger(func() { panic(42) })), "pânico: 42")
}

// Um pânico do próprio Go
func TestDivisao(t *testing.T) {
	zero := 0
	confira(t, "o erro de uma divisão por zero", mensagem(Proteger(func() { _ = 10 / zero })), "pânico: runtime error: integer divide by zero")
}
