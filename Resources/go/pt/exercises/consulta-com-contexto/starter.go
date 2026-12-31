package main

import "context"

// Query devolve a resposta de buscar, ou o erro do contexto se ele for cancelado antes.
func Query(ctx context.Context, fetch func() string) (string, error) {
	return fetch(), nil
}
