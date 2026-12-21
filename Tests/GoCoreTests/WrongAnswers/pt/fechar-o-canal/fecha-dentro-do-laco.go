package main

// Quadrados devolve os quadrados de 1 até n, produzidos numa goroutine.
func Quadrados(n int) []int {
	c := make(chan int)
	go func() {
		for i := 1; i <= n; i++ {
			c <- i * i
			close(c)
		}
	}()
	var lista []int
	for q := range c {
		lista = append(lista, q)
	}
	return lista
}
