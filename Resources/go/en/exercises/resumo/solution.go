package main

import "fmt"

// Summary returns a sentence like "Ana placed 3 orders".
func Summary(name string, orders int) string {
	return fmt.Sprintf("%s placed %d orders", name, orders)
}
