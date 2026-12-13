package main

import "testing"

var turma = map[string]int{"Ana": 7, "Bruno": 0, "Carla": 10}

// Quem tem nota
func TestComNota(t *testing.T) {
	confira(t, `Situacao(turma, "Ana")`, Situacao(turma, "Ana"), "nota 7")
	confira(t, `Situacao(turma, "Carla")`, Situacao(turma, "Carla"), "nota 10")
}

// Zero é uma nota
func TestZero(t *testing.T) {
	confira(t, `Situacao(turma, "Bruno")`, Situacao(turma, "Bruno"), "nota 0")
}

// Quem não está no mapa
func TestAusente(t *testing.T) {
	confira(t, `Situacao(turma, "Davi")`, Situacao(turma, "Davi"), "sem nota")
}

// Um mapa nil também pode ser lido
func TestMapaNil(t *testing.T) {
	confira(t, `Situacao(nil, "Ana")`, Situacao(nil, "Ana"), "sem nota")
}
