package main

// Compose returns a function that applies f and then g to the result: Compose(f, g)(x) is g(f(x)).
func Compose(f, g func(int) int) func(int) int {
	return func(x int) int {
		return g(f(x))
	}
}
