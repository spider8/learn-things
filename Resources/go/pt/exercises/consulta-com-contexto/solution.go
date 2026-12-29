package main

import "context"

// Consultar devolve a resposta de buscar, ou o erro do contexto se ele for cancelado antes.
func Consultar(ctx context.Context, buscar func() string) (string, error) {
	resposta := make(chan string, 1)
	go func() { resposta <- buscar() }()
	select {
	case r := <-resposta:
		return r, nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}
