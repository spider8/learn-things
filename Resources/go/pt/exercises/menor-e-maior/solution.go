package main

// Reais é um valor em dinheiro.
type Reais float64

// Numero diz quais tipos entram.
type Numero interface{ ~int | ~float64 }

// MenorEMaior devolve o menor e o maior dos valores, ou zeros se não houver nenhum.
func MenorEMaior[T Numero](valores []T) (menor, maior T) {
	if len(valores) == 0 {
		return
	}
	menor, maior = valores[0], valores[0]
	for _, v := range valores {
		if v < menor {
			menor = v
		}
		if v > maior {
			maior = v
		}
	}
	return
}
