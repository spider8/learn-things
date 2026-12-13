package main

import "testing"

func addOne(n int) int { return n + 1 }

func double(n int) int { return n * 2 }

// Adds one and then doubles
func TestAddThenDouble(t *testing.T) {
	check(t, "Compose(addOne, double)(5)", Compose(addOne, double)(5), 12)
}

// In the other order the result changes
func TestDoubleThenAdd(t *testing.T) {
	check(t, "Compose(double, addOne)(5)", Compose(double, addOne)(5), 11)
}

// Works with anonymous functions
func TestAnonymous(t *testing.T) {
	minus3 := func(n int) int { return n - 3 }
	square := func(n int) int { return n * n }
	check(t, "Compose(minus3, square)(1)", Compose(minus3, square)(1), 4)
}

// One composition can go into another
func TestChained(t *testing.T) {
	quadruple := Compose(double, double)
	check(t, "Compose(quadruple, addOne)(3)", Compose(quadruple, addOne)(3), 13)
}
