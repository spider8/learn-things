package main

import "fmt"

// Shows the unit price instead of the total.
func PriceTag(item string, price float64, qty int) string {
	return fmt.Sprintf("%dx %s: $%.2f", qty, item, price)
}
