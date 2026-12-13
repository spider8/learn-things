package main

import (
	"errors"
	"fmt"
	"testing"
)

// O erro puro
func TestPuro(t *testing.T) {
	confira(t, "PodeTentarDeNovo(ErrSemEstoque)", PodeTentarDeNovo(ErrSemEstoque), true)
}

// O erro embrulhado com o número do pedido
func TestEmbrulhado(t *testing.T) {
	err := fmt.Errorf("pedido 12: %w", ErrSemEstoque)
	confira(t, `PodeTentarDeNovo("pedido 12: sem estoque")`, PodeTentarDeNovo(err), true)
}

// Embrulhado duas vezes
func TestDuasCamadas(t *testing.T) {
	err := fmt.Errorf("checkout: %w", fmt.Errorf("pedido 12: %w", ErrSemEstoque))
	confira(t, "PodeTentarDeNovo com duas camadas", PodeTentarDeNovo(err), true)
}

// Outro erro com a mesma mensagem não conta
func TestOutroErro(t *testing.T) {
	confira(t, `PodeTentarDeNovo(errors.New("sem estoque"))`, PodeTentarDeNovo(errors.New("sem estoque")), false)
}

// Sem erro, não há o que repetir
func TestNil(t *testing.T) {
	confira(t, "PodeTentarDeNovo(nil)", PodeTentarDeNovo(nil), false)
}
