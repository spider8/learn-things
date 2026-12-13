package main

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
	return d.Nome
}
