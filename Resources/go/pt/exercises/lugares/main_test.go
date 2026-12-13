package main

import "testing"

// Cabem 45 mil pessoas
func TestCapacidade(t *testing.T) {
	confira(t, "Lugares()", int(Lugares()), 45000)
}
