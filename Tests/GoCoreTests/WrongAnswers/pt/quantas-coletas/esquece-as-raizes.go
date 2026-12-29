package main

func Coletas(alocado, vivo, raizes, gogc int) int {
	if gogc < 0 {
		return 0
	}
	return alocado / (vivo * gogc / 100)
}
