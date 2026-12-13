package main

// Applies g first: f(g(x)) instead of g(f(x)).
func Compose(f, g func(int) int) func(int) int {
	return func(x int) int {
		return f(g(x))
	}
}
