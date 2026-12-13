package main

import "fmt"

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

var nomes = []string{"domingo", "segunda", "terca", "quarta", "quinta", "sexta", "sabado"}

// String devolve o nome do dia, ou Dia(n) para um valor fora da lista.
func (d Dia) String() string {
	if d < 0 || int(d) >= len(nomes) {
		return fmt.Sprintf("Dia(%d)", int(d))
	}
	return nomes[d]
}
