package main

import "slices"

func Remover(nomes []string, i int) []string {
	if i == 0 {
		return nomes[1:]
	}
	if i == len(nomes)-1 {
		return nomes[:i]
	}
	return slices.Concat(nomes[:i], nomes[i+1:])
}
