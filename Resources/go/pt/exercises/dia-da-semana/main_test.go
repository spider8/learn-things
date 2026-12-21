package main

import (
	"fmt"
	"testing"
)

// As pontas da semana
func TestPontas(t *testing.T) {
	confira(t, "Domingo.String()", Domingo.String(), "domingo")
	confira(t, "Sabado.String()", Sabado.String(), "sabado")
}

// Todos os dias, na ordem
func TestTodos(t *testing.T) {
	var todos []string
	for d := Domingo; d <= Sabado; d++ {
		todos = append(todos, d.String())
	}
	confira(t, "os sete dias", todos, []string{"domingo", "segunda", "terca", "quarta", "quinta", "sexta", "sabado"})
}

// O fmt usa o método
func TestFmt(t *testing.T) {
	confira(t, `fmt.Sprint("hoje é ", Quarta)`, fmt.Sprint("hoje é ", Quarta), "hoje é quarta")
}

// Fora da lista
func TestInvalido(t *testing.T) {
	confira(t, "Dia(7).String()", Dia(7).String(), "Dia(7)")
	confira(t, "Dia(9).String()", Dia(9).String(), "Dia(9)")
	confira(t, "Dia(-1).String()", Dia(-1).String(), "Dia(-1)")
}
