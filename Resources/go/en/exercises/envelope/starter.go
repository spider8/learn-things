package main

type Address struct {
	Street string
	Number int
	City   string
}

type Recipient struct {
	Name string
	Address
}

// Envelope returns the name, the number with the street (or just the street) and the city, one per line.
func (r Recipient) Envelope() string {
	return r.Name
}
