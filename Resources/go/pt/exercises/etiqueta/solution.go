package main

import "fmt"

// Etiqueta monta a linha do cupom, como "3x café: R$ 13.50".
func Etiqueta(item string, preco float64, qtd int) string {
	return fmt.Sprintf("%dx %s: R$ %.2f", qtd, item, preco*float64(qtd))
}
