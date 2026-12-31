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
		{"pedido médio", 50, 15},
	}
}
