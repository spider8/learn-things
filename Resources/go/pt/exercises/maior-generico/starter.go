// Faça compilar: a restrição precisa garantir o operador >.

package main

// Max devolve o maior elemento de uma lista não vazia.
func Max[T any](list []T) T {
	largest := list[0]
	for _, v := range list[1:] {
		if v > largest {
			largest = v
		}
	}
	return largest
}
