package main

import "context"

func Consultar(ctx context.Context, buscar func() string) (string, error) {
	r := buscar()
	if ctx.Err() != nil {
		return "", ctx.Err()
	}
	return r, nil
}
