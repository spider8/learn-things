package main

import "fmt"

// Junta bool e int num case só e imprime com %v: o bool sai como true e false.
func ParaTexto(v any) string {
	switch x := v.(type) {
	case nil:
		return "vazio"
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
