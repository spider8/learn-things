package main

import (
	"context"
	"errors"
	"testing"
	"time"
)

// O erro da tarefa volta, e o contexto dela tem prazo
func TestTarefa(t *testing.T) {
	falha := errors.New("disco cheio")
	temPrazo := false
	err := ComLimite(context.Background(), time.Hour, func(ctx context.Context) error {
		_, temPrazo = ctx.Deadline()
		return falha
	})
	confira(t, "o erro da tarefa", err, falha)
	confira(t, "a tarefa recebeu um contexto com prazo", temPrazo, true)
}

// Durante a tarefa, o contexto ainda vale
func TestDurante(t *testing.T) {
	var durante error
	ComLimite(context.Background(), time.Hour, func(ctx context.Context) error {
		durante = ctx.Err()
		return nil
	})
	confira(t, "ctx.Err() dentro da tarefa", durante, nil)
}

// Depois da volta, o contexto está cancelado
func TestDepois(t *testing.T) {
	var guardado context.Context
	ComLimite(context.Background(), time.Hour, func(ctx context.Context) error {
		guardado = ctx
		return nil
	})
	confira(t, "ctx.Err() depois que ComLimite voltou", guardado.Err(), context.Canceled)
}

// Uma tarefa que falha também deixa o contexto cancelado
func TestDepoisDaFalha(t *testing.T) {
	var guardado context.Context
	ComLimite(context.Background(), time.Hour, func(ctx context.Context) error {
		guardado = ctx
		return errors.New("disco cheio")
	})
	confira(t, "ctx.Err() depois da falha", guardado.Err(), context.Canceled)
}
