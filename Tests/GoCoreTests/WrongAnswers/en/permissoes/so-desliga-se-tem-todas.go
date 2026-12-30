package main

// Permission is a set of permissions, one per bit.
type Permission uint8

const (
	Read Permission = 1 << iota
	Write
	Execute
)

// Has says whether all the permissions in q are in p.
func (p Permission) Has(q Permission) bool {
	return p&q == q
}

// With returns p with the permissions in q turned on.
func (p Permission) With(q Permission) Permission {
	return p | q
}

// Without returns p with the permissions in q turned off.
func (p Permission) Without(q Permission) Permission {
	if !p.Has(q) {
		return p
	}
	return p ^ q
}
