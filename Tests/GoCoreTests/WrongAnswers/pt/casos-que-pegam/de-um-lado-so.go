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
		{"o primeiro grátis", 100, 0},
	}
}
