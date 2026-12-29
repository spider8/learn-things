package main

import "fmt"

// Medidor conta os bytes escritos nele, sem guardar nenhum.
type Medidor struct{ Bytes int }

func (m *Medidor) Write(p []byte) (int, error) {
	m.Bytes += len(p)
	return len(p), nil
}

// Largura diz quantos bytes ocupa a linha de um produto.
func Largura(nome string, preco float64) int {
	var m Medidor
	fmt.Fprintf(&m, "%s: R$ %.2f", nome, preco)
	return m.Bytes
}
