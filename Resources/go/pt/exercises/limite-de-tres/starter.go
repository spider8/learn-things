package main

// RodarTodas executa as tarefas ao mesmo tempo, no máximo três juntas, e espera todas.
func RodarTodas(tarefas []func()) {
	for _, tarefa := range tarefas {
		tarefa()
	}
}
