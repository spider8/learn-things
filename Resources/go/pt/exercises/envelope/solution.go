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

// Envelope devolve o nome, a rua com o número (ou s/n) e a cidade, uma em cada linha.
func (r Recipient) Envelope() string {
	number := fmt.Sprint(r.Number)
	if r.Number == 0 {
		number = "s/n"
	}
	return fmt.Sprintf("%s\n%s, %s\n%s", r.Name, r.Street, number, r.City)
}
