package main

import "cmp"

// Maior devolve o maior elemento de uma lista não vazia.
func Maior[T cmp.Ordered](lista []T) T {
	maior := lista[len(lista)-1]
	for _, v := range lista[1:] {
		if v > maior {
			maior = v
		}
	}
	return maior
}
