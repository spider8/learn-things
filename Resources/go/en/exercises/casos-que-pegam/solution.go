package main

// Case is a line of the shipping test table.
type Case struct {
	Name  string
	Value int
	Want  int
}

// Cases returns the table.
func Cases() []Case {
	return []Case{
		{"empty order", 0, 0},
		{"the smallest order", 1, 15},
		{"the last one that pays", 99, 15},
		{"the first free one", 100, 0},
	}
}
