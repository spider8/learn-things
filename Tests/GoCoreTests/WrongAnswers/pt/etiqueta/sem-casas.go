package main

import "fmt"

// Usa %v, e o total sai sem as duas casas.
func Etiqueta(item string, preco float64, qtd int) string {
	return fmt.Sprintf("%dx %s: R$ %v", qtd, item, preco*float64(qtd))
}
