package main

func Merge(a, b <-chan int) <-chan int {
	out := make(chan int)
	go func() {
		defer close(out)
		open := 2
		for open > 0 {
			select {
			case v, ok := <-a:
				if !ok {
					open--
				}
				out <- v
			case v, ok := <-b:
				if !ok {
					open--
				}
				out <- v
			}
		}
	}()
	return out
}
