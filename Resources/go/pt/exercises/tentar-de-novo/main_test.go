package main

import (
	"errors"
	"fmt"
	"testing"
)

// O erro puro
func TestBare(t *testing.T) {
	check(t, "CanRetry(ErrOutOfStock)", CanRetry(ErrOutOfStock), true)
}

// O erro embrulhado com o número do pedido
func TestWrapped(t *testing.T) {
	err := fmt.Errorf("pedido 12: %w", ErrOutOfStock)
	check(t, `CanRetry("pedido 12: sem estoque")`, CanRetry(err), true)
}

// Embrulhado duas vezes
func TestTwoLayers(t *testing.T) {
	err := fmt.Errorf("checkout: %w", fmt.Errorf("pedido 12: %w", ErrOutOfStock))
	check(t, "CanRetry com duas camadas", CanRetry(err), true)
}

// Outro erro com a mesma mensagem não conta
func TestOtherError(t *testing.T) {
	check(t, `CanRetry(errors.New("sem estoque"))`, CanRetry(errors.New("sem estoque")), false)
}

// Sem erro, não há o que repetir
func TestNil(t *testing.T) {
	check(t, "CanRetry(nil)", CanRetry(nil), false)
}
