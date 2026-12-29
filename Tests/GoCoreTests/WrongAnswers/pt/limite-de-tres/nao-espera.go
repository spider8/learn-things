package main

func RodarTodas(tarefas []func()) {
	vagas := make(chan struct{}, 3)
	for _, tarefa := range tarefas {
		vagas <- struct{}{}
		go func() {
			defer func() { <-vagas }()
			tarefa()
		}()
	}
}
