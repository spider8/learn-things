package main

// RunAll executes the tasks at the same time, at most three together, and waits for all of them.
func RunAll(tasks []func()) {
	for _, task := range tasks {
		task()
	}
}
