package main

import "testing"

// Ana placed three orders
func TestAna(t *testing.T) {
	check(t, `Summary("Ana", 3)`, Summary("Ana", 3), "Ana placed 3 orders")
}

// Large numbers
func TestMany(t *testing.T) {
	check(t, `Summary("Downtown Store", 1200)`, Summary("Downtown Store", 1200), "Downtown Store placed 1200 orders")
}
