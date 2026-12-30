package main

import "testing"

// Turning on
func TestWith(t *testing.T) {
	p := Read.With(Execute)
	check(t, "Read.With(Execute).Has(Execute)", p.Has(Execute), true)
	check(t, "Read.With(Execute).Has(Write)", p.Has(Write), false)
	check(t, "turning on twice changes nothing", p.With(Execute), p)
}

// Turning off
func TestWithout(t *testing.T) {
	p := Read | Write | Execute
	p = p.Without(Write)
	check(t, "after Without(Write), Has(Write)", p.Has(Write), false)
	check(t, "after Without(Write), Has(Read)", p.Has(Read), true)
	check(t, "turning off what is already off", Read.Without(Execute), Read)
}

// Has requires all of them
func TestHasAll(t *testing.T) {
	p := Read | Write
	check(t, "(Read|Write).Has(Read|Write)", p.Has(Read|Write), true)
	check(t, "(Read|Write).Has(Read|Execute)", p.Has(Read|Execute), false)
}

// Several at once, with some of them already on
func TestSeveralAtOnce(t *testing.T) {
	check(t, "Read.With(Read|Write)", Read.With(Read|Write), Read|Write)
	check(t, "Read.Without(Read|Write)", Read.Without(Read|Write), 0)
}
