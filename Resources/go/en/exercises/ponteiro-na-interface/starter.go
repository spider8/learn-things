// Make it compile: the interface needs the one that has the method.

package main

// Switch is anything that turns on and off.
type Switch interface {
	Toggle()
}

// Lamp lights up and goes dark.
type Lamp struct {
	On bool
}

// Toggle flips the state of the lamp.
func (l *Lamp) Toggle() {
	l.On = !l.On
}

// Presses counts how many times TurnOn was called.
var Presses int

// TurnOn toggles the switch and counts the press.
func TurnOn(s Switch) {
	Presses++
	s.Toggle()
}

// NewLitLamp returns a lamp that is already on.
func NewLitLamp() Lamp {
	var l Lamp
	TurnOn(l)
	return l
}
