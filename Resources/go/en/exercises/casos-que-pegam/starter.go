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
		{"medium order", 50, 15},
	}
}
