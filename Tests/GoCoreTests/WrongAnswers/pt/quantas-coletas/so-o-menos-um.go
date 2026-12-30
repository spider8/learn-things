package main

// Coletas diz quantas vezes o coletor roda enquanto o programa aloca. Tudo em MB.
func Coletas(alocado, vivo, raizes, gogc int) int {
	if gogc == -1 {
		return 0
	}
	espaco := (vivo + raizes) * gogc / 100
	return alocado / espaco
}
