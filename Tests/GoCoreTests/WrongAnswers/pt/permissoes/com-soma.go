package main

// Permission é um conjunto de permissões, uma por bit.
type Permission uint8

const (
	Read Permission = 1 << iota
	Write
	Execute
)

// Has diz se todas as permissões de q estão em p.
func (p Permission) Has(q Permission) bool {
	return p&q == q
}

// With devolve p com as permissões de q ligadas.
func (p Permission) With(q Permission) Permission {
	if p.Has(q) {
		return p
	}
	return p + q
}

// Without devolve p com as permissões de q desligadas.
func (p Permission) Without(q Permission) Permission {
	return p &^ q
}
