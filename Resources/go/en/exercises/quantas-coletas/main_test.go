package main

import "testing"

// The chapter's example: 8 live, 2 of roots, a target of 18
func TestExample(t *testing.T) {
	check(t, "Collections(100, 8, 2, 100)", Collections(100, 8, 2, 100), 10)
}

// Twice the GOGC, half the collections
func TestDoubled(t *testing.T) {
	check(t, "Collections(100, 8, 2, 200)", Collections(100, 8, 2, 200), 5)
	check(t, "Collections(100, 8, 2, 50)", Collections(100, 8, 2, 50), 20)
}

// The more a program keeps live, the fewer times it collects
func TestMoreLive(t *testing.T) {
	check(t, "Collections(100, 48, 2, 100)", Collections(100, 48, 2, 100), 2)
}

// It almost reached the target, but didn't
func TestLeftover(t *testing.T) {
	check(t, "Collections(19, 8, 2, 100)", Collections(19, 8, 2, 100), 1)
	check(t, "Collections(9, 8, 2, 100)", Collections(9, 8, 2, 100), 0)
}

// Turned off
func TestOff(t *testing.T) {
	check(t, "Collections(100, 8, 2, -1)", Collections(100, 8, 2, -1), 0)
	check(t, "Collections(100, 8, 2, -100)", Collections(100, 8, 2, -100), 0)
}
