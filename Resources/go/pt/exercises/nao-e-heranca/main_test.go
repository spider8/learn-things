package main

import "testing"

// A assinatura da Ana
func TestAna(t *testing.T) {
	ana := Employee{Person: Person{Name: "Ana", Email: "ana@exemplo.com"}, Department: "Financeiro"}
	check(t, "Signature(ana)", Signature(ana), "Ana <ana@exemplo.com>, Financeiro")
}

// Contact continua funcionando com uma Person
func TestContact(t *testing.T) {
	bia := Person{Name: "Bia", Email: "bia@exemplo.com"}
	check(t, "Contact(bia)", Contact(bia), "Bia <bia@exemplo.com>")
}
