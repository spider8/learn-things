package main

type Caso struct {
	Nome  string
	Valor int
	Quero int
}

func Casos() []Caso {
	return []Caso{
		{"pedido vazio", 0, 0},
		{"pedido médio", 50, 15},
		{"pedido grande", 200, 0},
	}
}
