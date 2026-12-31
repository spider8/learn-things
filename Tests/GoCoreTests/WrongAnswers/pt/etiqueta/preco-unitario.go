package main

import "fmt"

// Mostra o preço unitário em vez do total.
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: R$ %.2f", qty, item, price)
}
