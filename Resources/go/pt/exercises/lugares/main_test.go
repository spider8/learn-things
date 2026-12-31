package main

import "testing"

// Cabem 45 mil pessoas
func TestCapacity(t *testing.T) {
	check(t, "Seats()", int(Seats()), 45000)
}
