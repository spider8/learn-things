package main

// Inverte devolve o texto com as letras na ordem contrária.
func Inverte(s string) string {
	resultado := ""
	for _, r := range s {
		resultado = string(r) + resultado
	}
	return resultado
}
