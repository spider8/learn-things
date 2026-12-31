package main

// Compose devolve uma função que aplica f e, no resultado, g: Compose(f, g)(x) vale g(f(x)).
func Compose(f, g func(int) int) func(int) int {
	return func(x int) int {
		return g(f(x))
	}
}
