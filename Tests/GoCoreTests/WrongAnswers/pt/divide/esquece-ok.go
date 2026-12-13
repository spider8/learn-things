package main

// Usa o return nu e esquece que ok começa em false.
func Divide(a, b int) (quociente, resto int, ok bool) {
	if b == 0 {
		return
	}
	quociente = a / b
	resto = a % b
	return
}
