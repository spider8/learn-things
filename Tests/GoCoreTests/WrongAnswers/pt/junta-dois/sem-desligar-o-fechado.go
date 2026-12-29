package main

func Juntar(a, b <-chan int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		abertos := 2
		for abertos > 0 {
			select {
			case v, ok := <-a:
				if !ok {
					abertos--
				}
				saida <- v
			case v, ok := <-b:
				if !ok {
					abertos--
				}
				saida <- v
			}
		}
	}()
	return saida
}
