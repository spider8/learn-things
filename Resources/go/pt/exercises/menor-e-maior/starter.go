package main

// Reais é um valor em dinheiro.
type Reais float64

// Numero diz quais tipos entram.
type Numero interface{ any }

// MenorEMaior devolve o menor e o maior dos valores, ou zeros se não houver nenhum.
func MenorEMaior[T Numero](valores []T) (menor, maior T) {
	return
}
