package main

// Compoe devolve uma função que aplica f e, no resultado, g: Compoe(f, g)(x) vale g(f(x)).
func Compoe(f, g func(int) int) func(int) int {
	return func(x int) int {
		return g(f(x))
	}
}
