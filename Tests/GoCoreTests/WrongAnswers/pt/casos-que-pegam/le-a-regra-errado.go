package main

type Case struct {
	Name  string
	Value int
	Want  int
}

func Cases() []Case {
	return []Case{
		{"pedido vazio", 0, 0},
		{"o menor pedido", 1, 15},
		{"o último que paga", 99, 15},
		{"cem ainda paga", 100, 15},
		{"o primeiro grátis", 101, 0},
	}
}
