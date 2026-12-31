package main

import "cmp"

// Max devolve o maior elemento de uma lista não vazia.
func Max[T cmp.Ordered](list []T) T {
	largest := list[len(list)-1]
	for _, v := range list[1:] {
		if v > largest {
			largest = v
		}
	}
	return largest
}
