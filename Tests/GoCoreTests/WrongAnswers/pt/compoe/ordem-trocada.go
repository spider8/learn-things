package main

// Aplica g primeiro: f(g(x)) em vez de g(f(x)).
func Compose(f, g func(int) int) func(int) int {
	return func(x int) int {
		return f(g(x))
	}
}
