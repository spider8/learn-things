package main

// Usa o return nu e esquece que ok começa em false.
func Divide(a, b int) (quotient, remainder int, ok bool) {
	if b == 0 {
		return
	}
	quotient = a / b
	remainder = a % b
	return
}
