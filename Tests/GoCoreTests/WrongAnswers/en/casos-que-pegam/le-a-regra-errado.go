package main

type Case struct {
	Name  string
	Value int
	Want  int
}

func Cases() []Case {
	return []Case{
		{"empty order", 0, 0},
		{"the smallest order", 1, 15},
		{"the last one that pays", 99, 15},
		{"a hundred still pays", 100, 15},
		{"the first free one", 101, 0},
	}
}
