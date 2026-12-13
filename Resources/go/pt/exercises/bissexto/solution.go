package main

// Bissexto diz se o ano tem 29 de fevereiro.
func Bissexto(ano int) bool {
	return ano%4 == 0 && (ano%100 != 0 || ano%400 == 0)
}
