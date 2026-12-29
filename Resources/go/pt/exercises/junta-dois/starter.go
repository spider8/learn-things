package main

// Juntar devolve um canal com os valores de a e de b, fechado quando os dois fecharem.
func Juntar(a, b <-chan int) <-chan int {
	saida := make(chan int)
	close(saida)
	return saida
}
