package main

// Squares devolve os quadrados de 1 até n, produzidos numa goroutine.
func Squares(n int) []int {
	c := make(chan int)
	go func() {
		for i := 1; i <= n; i++ {
			c <- i * i
			close(c)
		}
	}()
	var list []int
	for q := range c {
		list = append(list, q)
	}
	return list
}
