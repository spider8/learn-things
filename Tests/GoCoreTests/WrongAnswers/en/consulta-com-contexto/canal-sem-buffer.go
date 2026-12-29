package main

import "context"

func Query(ctx context.Context, fetch func() string) (string, error) {
	answer := make(chan string)
	go func() { answer <- fetch() }()
	select {
	case r := <-answer:
		return r, nil
	case <-ctx.Done():
		return "", ctx.Err()
	}
}
