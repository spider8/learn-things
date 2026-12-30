package main

import "fmt"

// ToText returns the value as text for a spreadsheet.
func ToText(v any) string {
	switch x := v.(type) {
	case nil:
		return "empty"
	case int:
		return fmt.Sprint(x)
	case float32, float64:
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
