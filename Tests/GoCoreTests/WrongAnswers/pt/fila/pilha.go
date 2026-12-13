package main

// Tira do fim: é uma pilha, não uma fila.
type Fila[T any] struct {
	itens []T
}

func (f *Fila[T]) Entrar(v T) {
	f.itens = append(f.itens, v)
}

func (f *Fila[T]) Sair() (T, bool) {
	if len(f.itens) == 0 {
		var zero T
		return zero, false
	}
	ultimo := f.itens[len(f.itens)-1]
	f.itens = f.itens[:len(f.itens)-1]
	return ultimo, true
}

func (f *Fila[T]) Tamanho() int {
	return len(f.itens)
}
