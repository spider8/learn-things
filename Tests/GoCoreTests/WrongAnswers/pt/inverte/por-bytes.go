package main

// Anda de byte em byte, de trás para a frente: as letras acentuadas se partem.
func Inverte(s string) string {
	resultado := ""
	for i := len(s) - 1; i >= 0; i-- {
		resultado += string(s[i])
	}
	return resultado
}
