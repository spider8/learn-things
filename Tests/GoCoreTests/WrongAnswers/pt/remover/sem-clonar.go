package main

import "slices"

func Remover(nomes []string, i int) []string {
	return slices.Delete(nomes, i, i+1)
}
