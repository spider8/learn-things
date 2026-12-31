package main

// n%2 == 1 para ímpar falha com negativos, mas aqui o erro é outro: pula o zero.
func Evens(v []int) []int {
	var evens []int
	for _, n := range v {
		if n != 0 && n%2 == 0 {
			evens = append(evens, n)
		}
	}
	return evens
}
