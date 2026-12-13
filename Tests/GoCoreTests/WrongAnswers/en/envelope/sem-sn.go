package main

import "fmt"

type Address struct {
	Street string
	Number int
	City   string
}

type Recipient struct {
	Name string
	Address
}

// Forgets the address without a number: writes 0.
func (r Recipient) Envelope() string {
	return fmt.Sprintf("%s\n%d %s\n%s", r.Name, r.Number, r.Street, r.City)
}
