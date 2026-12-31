package main

// Case é uma linha da tabela de testes do frete.
type Case struct {
	Name  string
	Value int
	Want  int
}

// Cases devolve a tabela.
func Cases() []Case {
	return []Case{
		{"pedido vazio", 0, 0},
		{"o menor pedido", 1, 15},
		{"o último que paga", 99, 15},
		{"o primeiro grátis", 100, 0},
	}
}
