package main

// n%2 == 1 para ímpar falha com negativos, mas aqui o erro é outro: pula o zero.
func Pares(v []int) []int {
	var pares []int
	for _, n := range v {
		if n != 0 && n%2 == 0 {
			pares = append(pares, n)
		}
	}
	return pares
}
