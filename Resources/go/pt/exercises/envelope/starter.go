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

// Envelope devolve o nome, a rua com o número (ou s/n) e a cidade, uma em cada linha.
func (r Recipient) Envelope() string {
	return r.Name
}
