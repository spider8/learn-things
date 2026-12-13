package main

import "fmt"

type Endereco struct {
	Rua    string
	Numero int
	Cidade string
}

type Destinatario struct {
	Nome string
	Endereco
}

// Esquece o endereço sem número: escreve 0.
func (d Destinatario) Envelope() string {
	return fmt.Sprintf("%s\n%s, %d\n%s", d.Nome, d.Rua, d.Numero, d.Cidade)
}
