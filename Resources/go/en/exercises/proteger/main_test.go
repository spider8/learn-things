package main

import "testing"

func message(err error) string {
	if err == nil {
		return "nil"
	}
	return err.Error()
}

// A function that ends well
func TestRight(t *testing.T) {
	ran := false
	err := Protect(func() { ran = true })
	check(t, "the function ran", ran, true)
	check(t, "the error", message(err), "nil")
}

// A panic with a string
func TestString(t *testing.T) {
	check(t, `the error of panic("out of paint")`, message(Protect(func() { panic("out of paint") })), "panic: out of paint")
}

// A panic with a number
func TestNumber(t *testing.T) {
	check(t, "the error of panic(42)", message(Protect(func() { panic(42) })), "panic: 42")
}

// A panic from Go itself
func TestDivision(t *testing.T) {
	zero := 0
	check(t, "the error of a division by zero", message(Protect(func() { _ = 10 / zero })), "panic: runtime error: integer divide by zero")
}
