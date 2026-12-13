// Faça compilar: Contato pede uma Pessoa, e recebe um Funcionario.

package main

type Pessoa struct {
	Nome  string
	Email string
}

type Funcionario struct {
	Pessoa
	Setor string
}

// Contato devolve o nome e o email, como "Ana <ana@exemplo.com>".
func Contato(p Pessoa) string {
	return p.Nome + " <" + p.Email + ">"
}

// Assinatura devolve o contato do funcionário seguido do setor.
func Assinatura(f Funcionario) string {
	return Contato(f) + ", " + f.Setor
}
