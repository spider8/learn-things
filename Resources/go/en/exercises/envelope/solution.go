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

// Envelope returns the name, the number with the street (or just the street) and the city, one per line.
func (r Recipient) Envelope() string {
	line := fmt.Sprintf("%d %s", r.Number, r.Street)
	if r.Number == 0 {
		line = r.Street
	}
	return fmt.Sprintf("%s\n%s\n%s", r.Name, line, r.City)
}
