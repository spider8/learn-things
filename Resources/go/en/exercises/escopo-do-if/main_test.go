package main

import "testing"

// The double goes over 100
func TestHigh(t *testing.T) {
	check(t, "Band(70)", Band(70), "high 140")
}

// The double stays below 100
func TestNormal(t *testing.T) {
	check(t, "Band(30)", Band(30), "normal 60")
}

// Exactly 100 doesn't go over
func TestEdge(t *testing.T) {
	check(t, "Band(50)", Band(50), "normal 100")
}
