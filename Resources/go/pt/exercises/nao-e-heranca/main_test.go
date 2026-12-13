package main

import "testing"

// A assinatura da Ana
func TestAna(t *testing.T) {
	ana := Funcionario{Pessoa: Pessoa{Nome: "Ana", Email: "ana@exemplo.com"}, Setor: "Financeiro"}
	confira(t, "Assinatura(ana)", Assinatura(ana), "Ana <ana@exemplo.com>, Financeiro")
}

// Contato continua funcionando com uma Pessoa
func TestContato(t *testing.T) {
	bia := Pessoa{Nome: "Bia", Email: "bia@exemplo.com"}
	confira(t, "Contato(bia)", Contato(bia), "Bia <bia@exemplo.com>")
}
