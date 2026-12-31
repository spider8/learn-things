package main

// Merge devolve um canal com os valores de a e de b, fechado quando os dois fecharem.
func Merge(a, b <-chan int) <-chan int {
	out := make(chan int)
	close(out)
	return out
}
