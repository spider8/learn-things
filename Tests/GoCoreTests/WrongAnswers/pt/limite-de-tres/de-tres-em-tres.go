package main

import "sync"

func RunAll(tasks []func()) {
	for i := 0; i < len(tasks); i += 3 {
		var wg sync.WaitGroup
		for _, task := range tasks[i:min(i+3, len(tasks))] {
			wg.Go(task)
		}
		wg.Wait()
	}
}
