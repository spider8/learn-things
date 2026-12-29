package main

type Caso struct {
	Nome  string
	Valor int
	Quero int
}

func Casos() []Caso {
	return []Caso{
		{"pedido vazio", 0, 0},
		{"o menor pedido", 1, 15},
		{"o último que paga", 99, 15},
		{"cem ainda paga", 100, 15},
		{"o primeiro grátis", 101, 0},
	}
}
