package main

import "fmt"

// Uses %v, and the total comes out without the two decimal places.
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: $%v", qty, item, price*float64(qty))
}
