package main

func Juntar(a, b <-chan int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		for {
			select {
			case v, ok := <-a:
				if !ok {
					return
				}
				saida <- v
			case v, ok := <-b:
				if !ok {
					return
				}
				saida <- v
			}
		}
	}()
	return saida
}
