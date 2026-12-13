package main

import "testing"

// Ana's signature
func TestAna(t *testing.T) {
	ana := Employee{Person: Person{Name: "Ana", Email: "ana@example.com"}, Department: "Finance"}
	check(t, "Signature(ana)", Signature(ana), "Ana <ana@example.com>, Finance")
}

// Contact still works with a Person
func TestContact(t *testing.T) {
	bia := Person{Name: "Bia", Email: "bia@example.com"}
	check(t, "Contact(bia)", Contact(bia), "Bia <bia@example.com>")
}
