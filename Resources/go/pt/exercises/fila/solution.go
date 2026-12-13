package main

// Fila guarda itens na ordem de chegada.
type Fila[T any] struct {
	itens []T
}

// Entrar põe v no fim da fila.
func (f *Fila[T]) Entrar(v T) {
	f.itens = append(f.itens, v)
}

// Sair tira e devolve o primeiro item, ou o valor zero e false se a fila está vazia.
func (f *Fila[T]) Sair() (T, bool) {
	if len(f.itens) == 0 {
		var zero T
		return zero, false
	}
	primeiro := f.itens[0]
	f.itens = f.itens[1:]
	return primeiro, true
}

// Tamanho diz quantos itens há na fila.
func (f *Fila[T]) Tamanho() int {
	return len(f.itens)
}
