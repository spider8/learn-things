package main

import "fmt"

// Cents é um valor em dinheiro, contado em centavos.
type Cents int

// String mostra o valor como R$ 12,34.
func (c Cents) String() string {
	return fmt.Sprintf("R$ %d,%02d", c/100, c%100)
}
