package main

type Case struct {
	Name  string
	Value int
	Want  int
}

func Cases() []Case {
	return []Case{
		{"empty order", 0, 0},
		{"medium order", 50, 15},
		{"large order", 200, 0},
	}
}
