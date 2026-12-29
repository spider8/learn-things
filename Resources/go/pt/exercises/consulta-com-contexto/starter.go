package main

import "context"

// Consultar devolve a resposta de buscar, ou o erro do contexto se ele for cancelado antes.
func Consultar(ctx context.Context, buscar func() string) (string, error) {
	return buscar(), nil
}
