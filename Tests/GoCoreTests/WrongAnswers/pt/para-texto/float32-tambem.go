package main

import "fmt"

// ParaTexto devolve o valor como texto para uma planilha.
func ParaTexto(v any) string {
	switch x := v.(type) {
	case nil:
		return "vazio"
	case int:
		return fmt.Sprint(x)
	case float32, float64:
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
