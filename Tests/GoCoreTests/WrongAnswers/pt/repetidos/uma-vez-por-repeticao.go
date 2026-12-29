package main

import "slices"

func Repetidos(itens []string) []string {
	visto := map[string]bool{}
	var repetidos []string
	for _, item := range itens {
		if visto[item] {
			repetidos = append(repetidos, item)
		}
		visto[item] = true
	}
	slices.Sort(repetidos)
	return repetidos
}
