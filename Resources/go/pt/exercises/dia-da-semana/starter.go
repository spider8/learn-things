package main

// Dia é um dia da semana.
type Dia int

const (
	Domingo Dia = iota
	Segunda
	Terca
	Quarta
	Quinta
	Sexta
	Sabado
)

// String devolve o nome do dia, ou Dia(n) para um valor fora da lista.
func (d Dia) String() string {
	return ""
}
