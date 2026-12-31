package main

import "testing"

// Ligar
func TestWith(t *testing.T) {
	p := Read.With(Execute)
	check(t, "Read.With(Execute).Has(Execute)", p.Has(Execute), true)
	check(t, "Read.With(Execute).Has(Write)", p.Has(Write), false)
	check(t, "ligar duas vezes não muda", p.With(Execute), p)
}

// Desligar
func TestWithout(t *testing.T) {
	p := Read | Write | Execute
	p = p.Without(Write)
	check(t, "depois de Without(Write), Has(Write)", p.Has(Write), false)
	check(t, "depois de Without(Write), Has(Read)", p.Has(Read), true)
	check(t, "desligar o que já está desligado", Read.Without(Execute), Read)
}

// Has exige todas
func TestHasAll(t *testing.T) {
	p := Read | Write
	check(t, "(Read|Write).Has(Read|Write)", p.Has(Read|Write), true)
	check(t, "(Read|Write).Has(Read|Execute)", p.Has(Read|Execute), false)
}

// Várias de uma vez, com uma parte já ligada
func TestSeveralAtOnce(t *testing.T) {
	check(t, "Read.With(Read|Write)", Read.With(Read|Write), Read|Write)
	check(t, "Read.Without(Read|Write)", Read.Without(Read|Write), 0)
}
