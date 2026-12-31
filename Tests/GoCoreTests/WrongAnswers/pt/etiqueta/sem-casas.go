package main

import "fmt"

// Usa %v, e o total sai sem as duas casas.
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: R$ %v", qty, item, price*float64(qty))
}
