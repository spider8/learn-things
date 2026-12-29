package main

import "context"

func Consultar(ctx context.Context, buscar func() string) (string, error) {
	resposta := make(chan string)
	go func() { resposta <- buscar() }()
	select {
	case r := <-resposta:
		return r, nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}
