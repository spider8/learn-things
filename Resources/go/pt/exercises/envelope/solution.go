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

// Envelope devolve o nome, a rua com o número (ou s/n) e a cidade, uma em cada linha.
func (d Destinatario) Envelope() string {
	numero := fmt.Sprint(d.Numero)
	if d.Numero == 0 {
		numero = "s/n"
	}
	return fmt.Sprintf("%s\n%s, %s\n%s", d.Nome, d.Rua, numero, d.Cidade)
}
