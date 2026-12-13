package main

import "fmt"

// PriceTag builds the receipt line, like "3x coffee: $13.50".
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: $%.2f", qty, item, price*float64(qty))
}
