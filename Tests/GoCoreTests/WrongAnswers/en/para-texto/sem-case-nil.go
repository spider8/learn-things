package main

import "fmt"

// Forgets case nil: the empty interface falls into default.
func ToText(v any) string {
	switch x := v.(type) {
	case int:
		return fmt.Sprint(x)
	case float64:
		return fmt.Sprintf("%.2f", x)
	case bool:
		if x {
			return "yes"
		}
		return "no"
	case string:
		return x
	default:
		return "?"
	}
}
