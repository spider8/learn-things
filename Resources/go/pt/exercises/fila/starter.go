package main

// Fila guarda itens na ordem de chegada.
type Fila[T any] struct {
}

// Entrar põe v no fim da fila.
func (f *Fila[T]) Entrar(v T) {
}

// Sair tira e devolve o primeiro item, ou o valor zero e false se a fila está vazia.
func (f *Fila[T]) Sair() (T, bool) {
	var zero T
	return zero, false
}

// Tamanho diz quantos itens há na fila.
func (f *Fila[T]) Tamanho() int {
	return 0
}
