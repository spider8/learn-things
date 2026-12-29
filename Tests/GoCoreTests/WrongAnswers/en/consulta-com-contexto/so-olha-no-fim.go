package main

import "context"

func Query(ctx context.Context, fetch func() string) (string, error) {
	r := fetch()
	if ctx.Err() != nil {
		return "", ctx.Err()
	}
	return r, nil
}
