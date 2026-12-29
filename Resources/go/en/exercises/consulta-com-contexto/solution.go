package main

import "context"

// Query returns fetch's answer, or the context's error if it is canceled first.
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
