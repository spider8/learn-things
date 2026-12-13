package main

import "fmt"

// Puts bool and int in a single case and prints with %v: the bool comes out as true and false.
func ToText(v any) string {
	switch x := v.(type) {
	case nil:
		return "empty"
	case int, bool:
		return fmt.Sprintf("%v", x)
	case float64:
		return fmt.Sprintf("%.2f", x)
	case string:
		return x
	default:
		return "?"
	}
}
