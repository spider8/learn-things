package main

import "fmt"

type Centavos int

// Usa %d nos centavos: 705 vira R$ 7,5.
func (c Centavos) String() string {
	return fmt.Sprintf("R$ %d,%d", int(c)/100, int(c)%100)
}
