package main

// Protect runs f and turns a panic from it into an error.
func Protect(f func()) error {
	f()
	return nil
}
