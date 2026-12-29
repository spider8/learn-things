package main

// Juntar devolve um canal com os valores de a e de b, fechado quando os dois fecharem.
func Juntar(a, b <-chan int) <-chan int {
	saida := make(chan int)
	go func() {
		defer close(saida)
		for a != nil || b != nil {
			select {
			case v, ok := <-a:
				if !ok {
					a = nil
					continue
				}
				saida <- v
			case v, ok := <-b:
				if !ok {
					b = nil
					continue
				}
				saida <- v
			}
		}
	}()
	return saida
}
