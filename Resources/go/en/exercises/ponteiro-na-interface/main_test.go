package main

import "testing"

// The lamp comes out lit
func TestLit(t *testing.T) {
	check(t, "NewLitLamp().On", NewLitLamp().On, true)
}
