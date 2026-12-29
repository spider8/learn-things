package main

import (
	"errors"
	"fmt"
)

// ErroDeCampo diz qual campo do cadastro está vazio.
type ErroDeCampo struct {
	Campo string
}

func (e ErroDeCampo) Error() string {
	return "campo vazio: " + e.Campo
}

// Cadastrar confere o nome e depois o email.
func Cadastrar(nome, email string) error {
	if nome == "" {
		return fmt.Errorf("cadastro: %v", ErroDeCampo{Campo: "nome"})
	}
	if email == "" {
		return fmt.Errorf("cadastro: %v", ErroDeCampo{Campo: "email"})
	}
	return nil
}

// CampoComErro diz qual campo falhou, ou "" se o erro for outro.
func CampoComErro(err error) string {
	var campo ErroDeCampo
	if errors.As(err, &campo) {
		return campo.Campo
	}
	return ""
}
