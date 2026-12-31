package main

type Case struct {
	Name  string
	Value int
	Want  int
}

func Cases() []Case {
	return []Case{
		{"pedido vazio", 0, 0},
		{"pedido médio", 50, 15},
		{"pedido grande", 200, 0},
	}
}
