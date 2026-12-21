package main

import (
	"reflect"
	"testing"
)

// Three increments
func TestCounts(t *testing.T) {
	var c Counter
	c.Increment()
	c.Increment()
	c.Increment()
	check(t, "the value after three increments", c.Value(), 3)
}

// Reset goes back to the start
func TestReset(t *testing.T) {
	var c Counter
	c.Increment()
	c.Reset()
	c.Increment()
	check(t, "the value after resetting and incrementing", c.Value(), 1)
}

// Two counters don't mix
func TestSeparate(t *testing.T) {
	var a, b Counter
	a.Increment()
	a.Increment()
	b.Increment()
	check(t, "a.Value()", a.Value(), 2)
	check(t, "b.Value()", b.Value(), 1)
}

// Every method takes a pointer
func TestPointer(t *testing.T) {
	check(t, "how many methods take a copy of Counter", reflect.TypeFor[Counter]().NumMethod(), 0)
}
