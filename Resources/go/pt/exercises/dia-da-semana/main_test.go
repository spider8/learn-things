package main

import (
	"fmt"
	"testing"
)

// As pontas da semana
func TestEnds(t *testing.T) {
	check(t, "Sunday.String()", Sunday.String(), "domingo")
	check(t, "Saturday.String()", Saturday.String(), "sabado")
}

// Todos os dias, na ordem
func TestAll(t *testing.T) {
	var all []string
	for d := Sunday; d <= Saturday; d++ {
		all = append(all, d.String())
	}
	check(t, "os sete dias", all, []string{"domingo", "segunda", "terca", "quarta", "quinta", "sexta", "sabado"})
}

// O fmt usa o método
func TestFmt(t *testing.T) {
	check(t, `fmt.Sprint("hoje é ", Wednesday)`, fmt.Sprint("hoje é ", Wednesday), "hoje é quarta")
}

// Fora da lista
func TestInvalid(t *testing.T) {
	check(t, "Day(7).String()", Day(7).String(), "Day(7)")
	check(t, "Day(9).String()", Day(9).String(), "Day(9)")
	check(t, "Day(-1).String()", Day(-1).String(), "Day(-1)")
}
