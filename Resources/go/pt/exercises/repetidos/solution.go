package main

import (
	"maps"
	"slices"
)

// Repetidos devolve, em ordem alfabética, os itens que aparecem mais de uma vez.
func Repetidos(itens []string) []string {
	visto := map[string]bool{}
	repetido := map[string]bool{}
	for _, item := range itens {
		if visto[item] {
			repetido[item] = true
		}
		visto[item] = true
	}
	return slices.Sorted(maps.Keys(repetido))
}
