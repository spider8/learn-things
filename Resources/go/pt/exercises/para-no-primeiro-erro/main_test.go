package main

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"time"
)

var errFalhou = errors.New("falhou")

// obediente espera o aviso para parar, por no máximo um segundo.
func obediente(paradas *atomic.Int64) func(context.Context) error {
	return func(ctx context.Context) error {
		defer paradas.Add(1)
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
func TestSemErro(t *testing.T) {
	var feitas atomic.Int64
	tarefa := func(context.Context) error { feitas.Add(1); return nil }
	confira(t, "o erro", Todas(context.Background(), []func(context.Context) error{tarefa, tarefa, tarefa}), nil)
	confira(t, "tarefas feitas", feitas.Load(), int64(3))
	confira(t, "o erro sem tarefa nenhuma", Todas(context.Background(), nil), nil)
}

// Uma falha, e as outras param
func TestPrimeiroErro(t *testing.T) {
	var paradas atomic.Int64
	falha := func(context.Context) error { time.Sleep(10 * time.Millisecond); return errFalhou }
	inicio := time.Now()
	err := Todas(context.Background(), []func(context.Context) error{obediente(&paradas), falha, obediente(&paradas)})
	confira(t, "o erro devolvido", err, errFalhou)
	confira(t, "voltou sem esperar o segundo inteiro", time.Since(inicio) < 500*time.Millisecond, true)
	confira(t, "as outras já tinham parado quando a função voltou", paradas.Load(), int64(2))
}

// Quem chamou também pode cancelar
func TestCanceladaDeFora(t *testing.T) {
	var paradas atomic.Int64
	ctx, cancelar := context.WithCancel(context.Background())
	time.AfterFunc(10*time.Millisecond, cancelar)
	err := Todas(ctx, []func(context.Context) error{obediente(&paradas), obediente(&paradas)})
	confira(t, "o erro devolvido", err, context.Canceled)
}

// Quem termina sem erro não cancela as outras
func TestSucessoNaoCancela(t *testing.T) {
	boa := func(context.Context) error { return nil }
	falhaDepois := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(30 * time.Millisecond):
			return errFalhou
		}
	}
	confira(t, "o erro devolvido", Todas(context.Background(), []func(context.Context) error{boa, falhaDepois}), errFalhou)
}

// Duas falhas de verdade: vale a que aconteceu primeiro, e não a primeira da lista
func TestDuasFalhas(t *testing.T) {
	falhaAoSerAvisada := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return errors.New("parou no meio")
		case <-time.After(time.Second):
			return nil
		}
	}
	falha := func(context.Context) error { return errFalhou }
	err := Todas(context.Background(), []func(context.Context) error{falhaAoSerAvisada, falha})
	confira(t, "o erro devolvido", err, errFalhou)
}
