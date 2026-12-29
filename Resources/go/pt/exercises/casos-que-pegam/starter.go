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
		{"pedido médio", 50, 15},
	}
}
