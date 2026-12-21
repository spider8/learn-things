package main

import "fmt"

// Summary returns a sentence like "Ana placed 3 orders".
func Summary(name string, orders int) string {
	return fmt.Sprintf("%v placed %v orders", orders, name)
}
