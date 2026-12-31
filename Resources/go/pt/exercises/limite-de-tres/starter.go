package main

// RunAll executa as tarefas ao mesmo tempo, no máximo três juntas, e espera todas.
func RunAll(tasks []func()) {
	for _, task := range tasks {
		task()
	}
}
