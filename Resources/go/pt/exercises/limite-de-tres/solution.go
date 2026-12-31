package main

import "sync"

// RunAll executa as tarefas ao mesmo tempo, no máximo três juntas, e espera todas.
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
