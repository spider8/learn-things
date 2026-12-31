package main

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"time"
)

var errFailed = errors.New("falhou")

// obedient espera o aviso para parar, por no máximo um segundo.
func obedient(stopped *atomic.Int64) func(context.Context) error {
	return func(ctx context.Context) error {
		defer stopped.Add(1)
		select {
		case <-ctx.Done():
			time.Sleep(20 * time.Millisecond) // arruma a casa antes de sair
			return ctx.Err()
		case <-time.After(time.Second):
			return nil
		}
	}
}

// Nenhuma falha
func TestNoError(t *testing.T) {
	var done atomic.Int64
	task := func(context.Context) error { done.Add(1); return nil }
	check(t, "o erro", All(context.Background(), []func(context.Context) error{task, task, task}), nil)
	check(t, "tarefas feitas", done.Load(), int64(3))
	check(t, "o erro sem tarefa nenhuma", All(context.Background(), nil), nil)
}

// Uma falha, e as outras param
func TestFirstError(t *testing.T) {
	var stopped atomic.Int64
	fails := func(context.Context) error { time.Sleep(10 * time.Millisecond); return errFailed }
	start := time.Now()
	err := All(context.Background(), []func(context.Context) error{obedient(&stopped), fails, obedient(&stopped)})
	check(t, "o erro devolvido", err, errFailed)
	check(t, "voltou sem esperar o segundo inteiro", time.Since(start) < 500*time.Millisecond, true)
	check(t, "as outras já tinham parado quando a função voltou", stopped.Load(), int64(2))
}

// Quem chamou também pode cancelar
func TestCanceledFromOutside(t *testing.T) {
	var stopped atomic.Int64
	ctx, cancel := context.WithCancel(context.Background())
	time.AfterFunc(10*time.Millisecond, cancel)
	err := All(ctx, []func(context.Context) error{obedient(&stopped), obedient(&stopped)})
	check(t, "o erro devolvido", err, context.Canceled)
}

// Quem termina sem erro não cancela as outras
func TestSuccessDoesNotCancel(t *testing.T) {
	good := func(context.Context) error { return nil }
	failsLater := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(30 * time.Millisecond):
			return errFailed
		}
	}
	check(t, "o erro devolvido", All(context.Background(), []func(context.Context) error{good, failsLater}), errFailed)
}

// Duas falhas de verdade: vale a que aconteceu primeiro, e não a primeira da lista
func TestTwoFailures(t *testing.T) {
	failsWhenTold := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return errors.New("parou no meio")
		case <-time.After(time.Second):
			return nil
		}
	}
	fails := func(context.Context) error { return errFailed }
	err := All(context.Background(), []func(context.Context) error{failsWhenTold, fails})
	check(t, "o erro devolvido", err, errFailed)
}
