package main

import "fmt"

type Cents int

// Divide como float64 e formata com %.2f: sai um ponto em vez da vírgula.
func (c Cents) String() string {
	return fmt.Sprintf("R$ %.2f", float64(c)/100)
}
