package main

import (
	"maps"
	"slices"
)

func Repeated(items []string) []string {
	seen := map[string]bool{}
	for _, item := range items {
		seen[item] = true
	}
	return slices.Sorted(maps.Keys(seen))
}
