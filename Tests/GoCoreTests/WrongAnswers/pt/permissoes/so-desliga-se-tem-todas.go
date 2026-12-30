package main

// Permissao é um conjunto de permissões, uma por bit.
type Permissao uint8

const (
	Ler Permissao = 1 << iota
	Escrever
	Executar
)

// Tem diz se todas as permissões de q estão em p.
func (p Permissao) Tem(q Permissao) bool {
	return p&q == q
}

// Com devolve p com as permissões de q ligadas.
func (p Permissao) Com(q Permissao) Permissao {
	return p | q
}

// Sem devolve p com as permissões de q desligadas.
func (p Permissao) Sem(q Permissao) Permissao {
	if !p.Tem(q) {
		return p
	}
	return p ^ q
}
