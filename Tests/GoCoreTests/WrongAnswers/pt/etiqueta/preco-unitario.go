package main

import "fmt"

// Mostra o preço unitário em vez do total.
func Etiqueta(item string, preco float64, qtd int) string {
	return fmt.Sprintf("%dx %s: R$ %.2f", qtd, item, preco)
}
