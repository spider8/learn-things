package main

// Caso é uma linha da tabela de testes do frete.
type Caso struct {
	Nome  string
	Valor int
	Quero int
}

// Casos devolve a tabela.
func Casos() []Caso {
	return []Caso{
		{"pedido vazio", 0, 0},
		{"o menor pedido", 1, 15},
		{"o último que paga", 99, 15},
		{"o primeiro grátis", 100, 0},
	}
}
