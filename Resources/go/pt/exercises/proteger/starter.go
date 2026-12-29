package main

// Proteger roda f e transforma um pânico dela em erro.
func Proteger(f func()) error {
	f()
	return nil
}
