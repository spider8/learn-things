package main

// IsLeap diz se o ano tem 29 de fevereiro.
func IsLeap(year int) bool {
	return year%4 == 0 && (year%100 != 0 || year%400 == 0)
}
