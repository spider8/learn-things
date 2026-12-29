package main

import "slices"

// Remover devolve os nomes sem o da posição i. A slice recebida não muda.
func Remover(nomes []string, i int) []string {
	return slices.Delete(slices.Clone(nomes), i, i+1)
}
