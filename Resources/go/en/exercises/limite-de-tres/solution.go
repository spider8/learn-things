package main

import "sync"

// RunAll executes the tasks at the same time, at most three together, and waits for all of them.
func RunAll(tasks []func()) {
	slots := make(chan struct{}, 3)
	var wg sync.WaitGroup
	for _, task := range tasks {
		wg.Go(func() {
			slots <- struct{}{}
			defer func() { <-slots }()
			task()
		})
	}
	wg.Wait()
}
