package main

import "testing"

// Um endereço com número
func TestComNumero(t *testing.T) {
	ana := Destinatario{
		Nome:     "Ana Souza",
		Endereco: Endereco{Rua: "Rua da Aurora", Numero: 52, Cidade: "Recife"},
	}
	confira(t, "ana.Envelope()", ana.Envelope(), "Ana Souza\nRua da Aurora, 52\nRecife")
}

// Sem número, vai s/n
func TestSemNumero(t *testing.T) {
	sitio := Destinatario{
		Nome:     "Sítio Boa Vista",
		Endereco: Endereco{Rua: "Estrada do Engenho", Cidade: "Gravatá"},
	}
	confira(t, "sitio.Envelope()", sitio.Envelope(), "Sítio Boa Vista\nEstrada do Engenho, s/n\nGravatá")
}
