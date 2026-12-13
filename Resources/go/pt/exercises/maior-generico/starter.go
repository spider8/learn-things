// Faça compilar: a restrição precisa garantir o operador >.

package main

// Maior devolve o maior elemento de uma lista não vazia.
func Maior[T any](lista []T) T {
	maior := lista[0]
	for _, v := range lista[1:] {
		if v > maior {
			maior = v
		}
	}
	return maior
}
