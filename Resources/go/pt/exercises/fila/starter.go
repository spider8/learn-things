package main

// Queue guarda itens na ordem de chegada.
type Queue[T any] struct {
}

// Enqueue põe v no fim da fila.
func (q *Queue[T]) Enqueue(v T) {
}

// Dequeue tira e devolve o primeiro item, ou o valor zero e false se a fila está vazia.
func (q *Queue[T]) Dequeue() (T, bool) {
	var zero T
	return zero, false
}

// Len diz quantos itens há na fila.
func (q *Queue[T]) Len() int {
	return 0
}
