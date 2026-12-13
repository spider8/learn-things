package main

type Permissao uint8

const (
	Ler Permissao = 1 << iota
	Escrever
	Executar
)

// Tem com != 0: basta uma das permissões.
func (p Permissao) Tem(q Permissao) bool {
	return p&q != 0
}

func (p Permissao) Com(q Permissao) Permissao {
	return p | q
}

func (p Permissao) Sem(q Permissao) Permissao {
	return p ^ q
}
