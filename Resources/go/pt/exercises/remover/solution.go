package main

import "slices"

// RemoveAt devolve os nomes sem o da posição i. A slice recebida não muda.
func RemoveAt(names []string, i int) []string {
	return slices.Delete(slices.Clone(names), i, i+1)
}
