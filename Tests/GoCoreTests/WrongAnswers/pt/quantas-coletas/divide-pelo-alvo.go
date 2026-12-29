package main

func Coletas(alocado, vivo, raizes, gogc int) int {
	if gogc < 0 {
		return 0
	}
	alvo := vivo + (vivo+raizes)*gogc/100
	return alocado / alvo
}
