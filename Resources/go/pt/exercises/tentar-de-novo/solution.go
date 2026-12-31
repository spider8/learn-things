package main

import "errors"

// ErrOutOfStock é a falha de um pedido que pode ser repetido mais tarde.
var ErrOutOfStock = errors.New("sem estoque")

// CanRetry diz se a falha foi falta de estoque, mesmo embrulhada.
func CanRetry(err error) bool {
	return errors.Is(err, ErrOutOfStock)
}
