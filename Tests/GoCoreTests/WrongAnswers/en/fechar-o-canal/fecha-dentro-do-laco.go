package main

// Squares returns the squares from 1 to n, produced in a goroutine.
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
