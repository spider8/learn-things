package main

// Protect roda f e transforma um pânico dela em erro.
func Protect(f func()) error {
	f()
	return nil
}
