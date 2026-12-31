// Faça compilar: a interface precisa de quem tem o método.

package main

// Switch é qualquer coisa que liga e desliga.
type Switch interface {
	Toggle()
}

// Lamp acende e apaga.
type Lamp struct {
	On bool
}

// Toggle troca o estado da lâmpada.
func (l *Lamp) Toggle() {
	l.On = !l.On
}

// Presses conta quantas vezes TurnOn foi chamada.
var Presses int

// TurnOn alterna o interruptor e conta o acionamento.
func TurnOn(s Switch) {
	Presses++
	s.Toggle()
}

// NewLitLamp devolve uma lâmpada já acesa.
func NewLitLamp() Lamp {
	var l Lamp
	TurnOn(l)
	return l
}
