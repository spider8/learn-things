package main

import "fmt"

// PriceTag monta a linha do cupom, como "3x café: R$ 13.50".
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: R$ %.2f", qty, item, price*float64(qty))
}
