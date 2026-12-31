package main

import (
	"reflect"
	"testing"
)

// Três incrementos
func TestCounts(t *testing.T) {
	var c Counter
	c.Increment()
	c.Increment()
	c.Increment()
	check(t, "o valor depois de três incrementos", c.Value(), 3)
}

// Reset volta ao começo
func TestReset(t *testing.T) {
	var c Counter
	c.Increment()
	c.Reset()
	c.Increment()
	check(t, "o valor depois de zerar e incrementar", c.Value(), 1)
}

// Dois contadores não se misturam
func TestSeparate(t *testing.T) {
	var a, b Counter
	a.Increment()
	a.Increment()
	b.Increment()
	check(t, "a.Value()", a.Value(), 2)
	check(t, "b.Value()", b.Value(), 1)
}

// Todos os métodos recebem um ponteiro
func TestPointer(t *testing.T) {
	check(t, "quantos métodos recebem uma cópia de Counter", reflect.TypeFor[Counter]().NumMethod(), 0)
}
