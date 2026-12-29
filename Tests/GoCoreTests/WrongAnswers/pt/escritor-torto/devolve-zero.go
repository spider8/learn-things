package main

import "fmt"

type Medidor struct{ Bytes int }

func (m *Medidor) Write(p []byte) (int, error) {
	m.Bytes += len(p)
	return 0, nil
}

func Largura(nome string, preco float64) int {
	var m Medidor
	fmt.Fprintf(&m, "%s: R$ %.2f", nome, preco)
	return m.Bytes
}
