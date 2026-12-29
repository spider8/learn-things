package main

import "slices"

func Remover(nomes []string, i int) []string {
	copia := slices.Clone(nomes)
	copia[i] = copia[len(copia)-1]
	return copia[:len(copia)-1]
}
