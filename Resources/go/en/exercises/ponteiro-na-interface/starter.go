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

// TurnOn toggles the switch.
func TurnOn(s Switch) {
	s.Toggle()
}

// NewLitLamp returns a lamp that is already on.
func NewLitLamp() Lamp {
	var l Lamp
	TurnOn(l)
	return l
}
