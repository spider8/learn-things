package main

import (
	"errors"
	"fmt"
	"testing"
)

// Tudo preenchido
func TestRight(t *testing.T) {
	check(t, `SignUp("Ana", "ana@x.com") == nil`, SignUp("Ana", "ana@x.com") == nil, true)
}

// A mensagem tem o prefixo e o campo
func TestMessage(t *testing.T) {
	err := SignUp("", "ana@x.com")
	check(t, `o erro de SignUp("", "ana@x.com") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), "cadastro: campo vazio: nome")
	}
}

// O nome vem antes do email
func TestOrder(t *testing.T) {
	check(t, `o campo de SignUp("", "")`, FailedField(SignUp("", "")), "nome")
	check(t, `o campo de SignUp("Ana", "")`, FailedField(SignUp("Ana", "")), "email")
}

// O FieldError continua dentro do erro devolvido
func TestWrapped(t *testing.T) {
	var field FieldError
	check(t, "errors.As acha o FieldError", errors.As(SignUp("Ana", ""), &field), true)
	check(t, "o campo achado", field.Field, "email")
}

// FailedField olha através de várias camadas
func TestLayers(t *testing.T) {
	err := fmt.Errorf("salvando: %w", fmt.Errorf("conferindo: %w", FieldError{Field: "cep"}))
	check(t, "o campo de um erro embrulhado duas vezes", FailedField(err), "cep")
}

// O campo vem do FieldError, e não do texto da mensagem
func TestMessageText(t *testing.T) {
	wrapped := fmt.Errorf("salvando: %w (linha 3 da planilha)", FieldError{Field: "cep"})
	check(t, "o campo de um erro com texto depois do %w", FailedField(wrapped), "cep")
	same := errors.New("cadastro: campo vazio: nome")
	check(t, "o campo de um errors.New com o mesmo texto, que não é um FieldError", FailedField(same), "")
}

// Outro erro, e nenhum
func TestOther(t *testing.T) {
	check(t, "o campo de um erro qualquer", FailedField(errors.New("sem rede")), "")
	check(t, "o campo de nil", FailedField(nil), "")
}

// O erro do email leva o mesmo prefixo
func TestEmailMessage(t *testing.T) {
	err := SignUp("Ana", "")
	check(t, `o erro de SignUp("Ana", "") existe`, err != nil, true)
	if err != nil {
		check(t, "a mensagem", err.Error(), "cadastro: campo vazio: email")
	}
}
