package main

import (
	"fmt"
	"testing"
)

// From the middle, with the others in the same order
func TestMiddle(t *testing.T) {
	check(t, "without position 1", RemoveAt([]string{"Ana", "Bill", "Cora", "Dan"}, 1), []string{"Ana", "Cora", "Dan"})
}

// The first and the last
func TestEnds(t *testing.T) {
	check(t, "without position 0", RemoveAt([]string{"Ana", "Bill", "Cora"}, 0), []string{"Bill", "Cora"})
	check(t, "without position 2", RemoveAt([]string{"Ana", "Bill", "Cora"}, 2), []string{"Ana", "Bill"})
}

// The only one
func TestOnly(t *testing.T) {
	check(t, "len without the only name", len(RemoveAt([]string{"Ana"}, 0)), 0)
}

// The slice it receives stays the same
func TestOriginal(t *testing.T) {
	names := []string{"Ana", "Bill", "Cora", "Dan"}
	RemoveAt(names, 1)
	check(t, "the original", names, []string{"Ana", "Bill", "Cora", "Dan"})
	RemoveAt(names, 3)
	check(t, "the original, after removing the last", names, []string{"Ana", "Bill", "Cora", "Dan"})
}

// The returned slice doesn't share the array with the received one
func TestIndependent(t *testing.T) {
	for i := range 3 {
		names := []string{"Ana", "Bill", "Cora"}
		shorter := RemoveAt(names, i)
		for j := range shorter {
			shorter[j] = "Zed"
		}
		check(t, fmt.Sprintf("the original after removing position %d and changing the returned one", i), names, []string{"Ana", "Bill", "Cora"})
	}
}

// Only the one at that position goes, even with another equal name
func TestRepeatedName(t *testing.T) {
	check(t, "without position 0", RemoveAt([]string{"Ana", "Bill", "Ana"}, 0), []string{"Bill", "Ana"})
}
