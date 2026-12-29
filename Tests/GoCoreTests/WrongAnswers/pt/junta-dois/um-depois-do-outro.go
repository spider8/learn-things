package main

func Juntar(a, b <-chan int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		for v := range a {
			saida <- v
		}
		for v := range b {
			saida <- v
		}
	}()
	return saida
}
