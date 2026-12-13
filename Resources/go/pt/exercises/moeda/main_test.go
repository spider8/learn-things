package main

import (
	"fmt"
	"testing"
)

// Reais e centavos
func TestComum(t *testing.T) {
	confira(t, "Centavos(1234).String()", Centavos(1234).String(), "R$ 12,34")
}

// Centavos com um dígito ganham um zero
func TestZeroAEsquerda(t *testing.T) {
	confira(t, "Centavos(705).String()", Centavos(705).String(), "R$ 7,05")
}

// Menos de um real
func TestSoCentavos(t *testing.T) {
	confira(t, "Centavos(9).String()", Centavos(9).String(), "R$ 0,09")
}

// Valores redondos
func TestRedondo(t *testing.T) {
	confira(t, "Centavos(150000).String()", Centavos(150000).String(), "R$ 1500,00")
}

// O fmt usa o método String sozinho
func TestNoPrintln(t *testing.T) {
	confira(t, "fmt.Sprint(Centavos(250))", fmt.Sprint(Centavos(250)), "R$ 2,50")
	confira(t, `fmt.Sprintf("total: %v", Centavos(1999))`, fmt.Sprintf("total: %v", Centavos(1999)), "total: R$ 19,99")
}
