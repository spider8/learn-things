package main

import (
	"fmt"
	"testing"
)

// Reais e centavos
func TestCommon(t *testing.T) {
	check(t, "Cents(1234).String()", Cents(1234).String(), "R$ 12,34")
}

// Centavos com um dígito ganham um zero
func TestLeadingZero(t *testing.T) {
	check(t, "Cents(705).String()", Cents(705).String(), "R$ 7,05")
}

// Menos de um real
func TestOnlyCents(t *testing.T) {
	check(t, "Cents(9).String()", Cents(9).String(), "R$ 0,09")
}

// Valores redondos
func TestRound(t *testing.T) {
	check(t, "Cents(150000).String()", Cents(150000).String(), "R$ 1500,00")
}

// O fmt usa o método String sozinho
func TestInPrintln(t *testing.T) {
	check(t, "fmt.Sprint(Cents(250))", fmt.Sprint(Cents(250)), "R$ 2,50")
	check(t, `fmt.Sprintf("total: %v", Cents(1999))`, fmt.Sprintf("total: %v", Cents(1999)), "total: R$ 19,99")
}
