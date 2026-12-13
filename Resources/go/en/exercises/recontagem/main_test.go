package main

import "testing"

// Five hits and two misses
func TestFiveAndTwo(t *testing.T) {
	check(t, "Score(5, 2)", Score(5, 2), 13)
}

// With no misses, only the hits count
func TestNoMisses(t *testing.T) {
	check(t, "Score(4, 0)", Score(4, 0), 12)
}

// The score can go negative
func TestNegative(t *testing.T) {
	check(t, "Score(0, 3)", Score(0, 3), -3)
}
