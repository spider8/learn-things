package main

import "testing"

// It holds 45 thousand people
func TestCapacity(t *testing.T) {
	check(t, "Seats()", int(Seats()), 45000)
}
