package main

// Dollars é um valor em dinheiro.
type Dollars float64

// Number diz quais tipos entram.
type Number interface{ ~int | ~float64 }

// Bounds devolve o menor e o maior dos valores, ou zeros se não houver nenhum.
func Bounds[T Number](values []T) (low, high T) {
	if len(values) == 0 {
		return
	}
	low, high = values[0], values[0]
	for _, v := range values {
		if v < low {
			low = v
		}
		if v > high {
			high = v
		}
	}
	return
}
