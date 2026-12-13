package main

import "testing"

// 1 has already arrived
func TestOne(t *testing.T) {
	check(t, "Steps(1)", Steps(1), 0)
}

// 6, 3, 10, 5, 16, 8, 4, 2, 1
func TestSix(t *testing.T) {
	check(t, "Steps(6)", Steps(6), 8)
}

// A power of 2 only divides
func TestPowerOfTwo(t *testing.T) {
	check(t, "Steps(64)", Steps(64), 6)
}

// 27 climbs a lot before coming down
func TestTwentySeven(t *testing.T) {
	check(t, "Steps(27)", Steps(27), 111)
}

// Zero and negative numbers take no steps
func TestBelowTwo(t *testing.T) {
	check(t, "Steps(0)", Steps(0), 0)
	check(t, "Steps(-4)", Steps(-4), 0)
}
