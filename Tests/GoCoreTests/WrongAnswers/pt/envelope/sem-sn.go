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

// Esquece o endereço sem número: escreve 0.
func (r Recipient) Envelope() string {
	return fmt.Sprintf("%s\n%s, %d\n%s", r.Name, r.Street, r.Number, r.City)
}
