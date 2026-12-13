package main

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

// Não confere o intervalo: Dia(9) é um pânico.
func (d Dia) String() string {
	return nomes[d]
}
