package main

import "fmt"

// Esquece o case nil: a interface vazia cai no default.
func ParaTexto(v any) string {
	switch x := v.(type) {
	case int:
		return fmt.Sprint(x)
	case float64:
		return fmt.Sprintf("%.2f", x)
	case bool:
		if x {
			return "sim"
		}
		return "não"
	case string:
		return x
	default:
		return "?"
	}
}
