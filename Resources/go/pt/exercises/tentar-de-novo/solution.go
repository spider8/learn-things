package main

import "errors"

// ErrSemEstoque é a falha de um pedido que pode ser repetido mais tarde.
var ErrSemEstoque = errors.New("sem estoque")

// PodeTentarDeNovo diz se a falha foi falta de estoque, mesmo embrulhada.
func PodeTentarDeNovo(err error) bool {
	return errors.Is(err, ErrSemEstoque)
}
