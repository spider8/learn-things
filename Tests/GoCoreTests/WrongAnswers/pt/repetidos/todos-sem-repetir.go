package main

import (
	"maps"
	"slices"
)

func Repetidos(itens []string) []string {
	visto := map[string]bool{}
	for _, item := range itens {
		visto[item] = true
	}
	return slices.Sorted(maps.Keys(visto))
}
