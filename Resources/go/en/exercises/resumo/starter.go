// Make it pass go vet: the verbs don't match the values.

package main

import "fmt"

// Summary returns a sentence like "Ana placed 3 orders".
func Summary(name string, orders int) string {
	return fmt.Sprintf("%d placed %s orders", name, orders)
}
