package main

import (
	"fmt"
	"testing"
)

// Only the ones that show up again, once each
func TestRepeated(t *testing.T) {
	check(t, "Repeated", fmt.Sprint(Repeated([]string{"bread", "coffee", "bread", "cake", "coffee", "bread"})), "[bread coffee]")
}

// In alphabetical order, whatever order they come in
func TestOrder(t *testing.T) {
	items := []string{"plum", "pear", "lime", "fig", "date", "plum", "pear", "lime", "fig", "date"}
	for range 5 {
		check(t, "Repeated", fmt.Sprint(Repeated(items)), "[date fig lime pear plum]")
	}
}

// No repetition, and the empty list
func TestNone(t *testing.T) {
	check(t, "how many, with no repetition", len(Repeated([]string{"a", "b", "c"})), 0)
	check(t, "how many, with the empty list", len(Repeated(nil)), 0)
}
