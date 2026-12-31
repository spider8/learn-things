package main

// Divide devolve o quociente e o resto de a por b. Com b igual a zero, devolve ok falso.
func Divide(a, b int) (quotient, remainder int, ok bool) {
	if b <= 0 {
		return 0, 0, false
	}
	return a / b, a % b, true
}
