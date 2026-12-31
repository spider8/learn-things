package main

// Anda de byte em byte, de trás para a frente: as letras acentuadas se partem.
func Reverse(s string) string {
	result := ""
	for i := len(s) - 1; i >= 0; i-- {
		result += string(s[i])
	}
	return result
}
