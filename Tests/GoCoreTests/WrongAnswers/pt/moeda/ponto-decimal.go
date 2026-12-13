package main

import "fmt"

type Centavos int

// Divide como float64 e formata com %.2f: sai um ponto em vez da vírgula.
func (c Centavos) String() string {
	return fmt.Sprintf("R$ %.2f", float64(c)/100)
}
