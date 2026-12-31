package main

// Dollars é um valor em dinheiro.
type Dollars float64

// Number diz quais tipos entram.
type Number interface{ any }

// Bounds devolve o menor e o maior dos valores, ou zeros se não houver nenhum.
func Bounds[T Number](values []T) (low, high T) {
	return
}
