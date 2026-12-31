package main

import (
	"context"
	"errors"
	"testing"
	"time"
)

// O erro da tarefa volta, e o contexto dela tem prazo
func TestTask(t *testing.T) {
	failure := errors.New("disco cheio")
	hasDeadline := false
	err := WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		_, hasDeadline = ctx.Deadline()
		return failure
	})
	check(t, "o erro da tarefa", err, failure)
	check(t, "a tarefa recebeu um contexto com prazo", hasDeadline, true)
}

// Durante a tarefa, o contexto ainda vale
func TestDuring(t *testing.T) {
	var during error
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		during = ctx.Err()
		return nil
	})
	check(t, "ctx.Err() dentro da tarefa", during, nil)
}

// Depois da volta, o contexto está cancelado
func TestAfter(t *testing.T) {
	var kept context.Context
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		kept = ctx
		return nil
	})
	check(t, "ctx.Err() depois que WithLimit voltou", kept.Err(), context.Canceled)
}

// Uma tarefa que falha também deixa o contexto cancelado
func TestAfterFailure(t *testing.T) {
	var kept context.Context
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		kept = ctx
		return errors.New("disco cheio")
	})
	check(t, "ctx.Err() depois da falha", kept.Err(), context.Canceled)
}
