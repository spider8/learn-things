package main

type Reais float64

type Numero interface{ ~int | ~float64 }

func MenorEMaior[T Numero](valores []T) (menor, maior T) {
	menor, maior = valores[0], valores[0]
	for _, v := range valores {
		menor = min(menor, v)
		maior = max(maior, v)
	}
	return
}
