package main

import (
	"maps"
	"slices"
)

// Repeated returns, in alphabetical order, the items that show up more than once.
func Repeated(items []string) []string {
	seen := map[string]bool{}
	repeated := map[string]bool{}
	for _, item := range items {
		if seen[item] {
			repeated[item] = true
		}
		seen[item] = true
	}
	return slices.Sorted(maps.Keys(repeated))
}
