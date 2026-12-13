package main

import "testing"

// Adds at the end
func TestAtTheEnd(t *testing.T) {
	check(t, `Add([bread milk], "coffee")`, Add([]string{"bread", "milk"}, "coffee"), []string{"bread", "milk", "coffee"})
}

// Works on a nil list
func TestNil(t *testing.T) {
	check(t, `Add(nil, "coffee")`, Add(nil, "coffee"), []string{"coffee"})
}
