package main

import (
	"maps"
	"slices"
)

// Repeated devolve, em ordem alfabética, os itens que aparecem mais de uma vez.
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
