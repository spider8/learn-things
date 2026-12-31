package main

import "testing"

var class = map[string]int{"Ana": 7, "Bruno": 0, "Carla": 10}

// Quem tem nota
func TestWithGrade(t *testing.T) {
	check(t, `Status(turma, "Ana")`, Status(class, "Ana"), "nota 7")
	check(t, `Status(turma, "Carla")`, Status(class, "Carla"), "nota 10")
}

// Zero é uma nota
func TestZero(t *testing.T) {
	check(t, `Status(turma, "Bruno")`, Status(class, "Bruno"), "nota 0")
}

// Quem não está no mapa
func TestMissing(t *testing.T) {
	check(t, `Status(turma, "Davi")`, Status(class, "Davi"), "sem nota")
}

// Um mapa nil também pode ser lido
func TestNilMap(t *testing.T) {
	check(t, `Status(nil, "Ana")`, Status(nil, "Ana"), "sem nota")
}
