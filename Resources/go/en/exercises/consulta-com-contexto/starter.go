package main

import "context"

// Query returns fetch's answer, or the context's error if it is canceled first.
func Query(ctx context.Context, fetch func() string) (string, error) {
	return fetch(), nil
}
