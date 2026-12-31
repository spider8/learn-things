// Faça compilar: falta pouco para o Meter ser um io.Writer.

package main

import "fmt"

// Meter conta os bytes escritos nele, sem guardar nenhum.
type Meter struct{ Bytes int }

func (m *Meter) Write(p []byte) int {
	m.Bytes += len(p)
	return len(p)
}

// Width diz quantos bytes ocupa a linha de um produto.
func Width(name string, price float64) int {
	var m Meter
	fmt.Fprintf(&m, "%s: R$ %.2f", name, price)
	return m.Bytes
}
