package main

import "testing"

// Inteiros, com o menor no meio
func TestInteiros(t *testing.T) {
	menor, maior := MenorEMaior([]int{7, 3, 9, 5})
	confira(t, "o menor", menor, 3)
	confira(t, "o maior", maior, 9)
}

// Todos negativos
func TestNegativos(t *testing.T) {
	menor, maior := MenorEMaior([]float64{-2.5, -0.5, -8})
	confira(t, "o menor", menor, -8.0)
	confira(t, "o maior", maior, -0.5)
}

// Um tipo feito a partir de float64
func TestReais(t *testing.T) {
	menor, maior := MenorEMaior([]Reais{19.90, 4.50, 12})
	confira(t, "o menor", menor, Reais(4.50))
	confira(t, "o maior", maior, Reais(19.90))
}

// Um valor só, e nenhum
func TestPoucos(t *testing.T) {
	menor, maior := MenorEMaior([]int{4})
	confira(t, "o menor de um só", menor, 4)
	confira(t, "o maior de um só", maior, 4)
	menor, maior = MenorEMaior([]int{})
	confira(t, "o menor de nenhum", menor, 0)
	confira(t, "o maior de nenhum", maior, 0)
}

// Um tipo feito a partir de int
func TestOutroTipo(t *testing.T) {
	type Andar int
	menor, maior := MenorEMaior([]Andar{3, -1, 12})
	confira(t, "o menor", menor, -1)
	confira(t, "o maior", maior, 12)
}
