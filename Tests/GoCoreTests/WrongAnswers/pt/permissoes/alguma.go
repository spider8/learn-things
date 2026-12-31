package main

type Permission uint8

const (
	Read Permission = 1 << iota
	Write
	Execute
)

// Has com != 0: basta uma das permissões.
func (p Permission) Has(q Permission) bool {
	return p&q != 0
}

func (p Permission) With(q Permission) Permission {
	return p | q
}

func (p Permission) Without(q Permission) Permission {
	return p ^ q
}
