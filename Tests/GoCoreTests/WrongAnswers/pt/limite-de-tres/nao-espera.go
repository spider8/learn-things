package main

func RunAll(tasks []func()) {
	slots := make(chan struct{}, 3)
	for _, task := range tasks {
		slots <- struct{}{}
		go func() {
			defer func() { <-slots }()
			task()
		}()
	}
}
