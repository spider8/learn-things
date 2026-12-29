package main

import "errors"

// ErroDeSenha diz por que uma senha foi recusada.
type ErroDeSenha struct {
	Motivo string
}

func (e *ErroDeSenha) Error() string {
	return "senha recusada: " + e.Motivo
}

func conferir(senha string) *ErroDeSenha {
	if len(senha) < 8 {
		return &ErroDeSenha{Motivo: "curta demais"}
	}
	return nil
}

// Entrar devolve um erro só quando a senha é recusada.
func Entrar(senha string) error {
	if e := conferir(senha); e != nil {
		return errors.New(e.Error())
	}
	return nil
}
