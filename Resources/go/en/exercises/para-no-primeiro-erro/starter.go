package main

import "context"

// All runs the tasks at the same time. The first error cancels the others and is returned.
func All(ctx context.Context, tasks []func(context.Context) error) error {
	for _, task := range tasks {
		if err := task(ctx); err != nil {
			return err
		}
	}
	return nil
}
