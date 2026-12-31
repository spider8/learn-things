package main

import "context"

// Query devolve a resposta de buscar, ou o erro do contexto se ele for cancelado antes.
func Query(ctx context.Context, fetch func() string) (string, error) {
	answer := make(chan string, 1)
	go func() { answer <- fetch() }()
	select {
	case r := <-answer:
		return r, nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}
