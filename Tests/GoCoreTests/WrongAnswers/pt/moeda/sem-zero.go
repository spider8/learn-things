package main

import "fmt"

type Cents int

// Usa %d nos centavos: 705 vira R$ 7,5.
func (c Cents) String() string {
	return fmt.Sprintf("R$ %d,%d", int(c)/100, int(c)%100)
}
