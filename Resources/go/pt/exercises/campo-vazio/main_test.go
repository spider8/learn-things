package main

import (
	"errors"
	"fmt"
	"testing"
)

// Tudo preenchido
func TestCerto(t *testing.T) {
	confira(t, `Cadastrar("Ana", "ana@x.com") == nil`, Cadastrar("Ana", "ana@x.com") == nil, true)
}

// A mensagem tem o prefixo e o campo
func TestMensagem(t *testing.T) {
	err := Cadastrar("", "ana@x.com")
	confira(t, `o erro de Cadastrar("", "ana@x.com") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), "cadastro: campo vazio: nome")
	}
}

// O nome vem antes do email
func TestOrdem(t *testing.T) {
	confira(t, `o campo de Cadastrar("", "")`, CampoComErro(Cadastrar("", "")), "nome")
	confira(t, `o campo de Cadastrar("Ana", "")`, CampoComErro(Cadastrar("Ana", "")), "email")
}

// O ErroDeCampo continua dentro do erro devolvido
func TestEmbrulhado(t *testing.T) {
	var campo ErroDeCampo
	confira(t, "errors.As acha o ErroDeCampo", errors.As(Cadastrar("Ana", ""), &campo), true)
	confira(t, "o campo achado", campo.Campo, "email")
}

// CampoComErro olha através de várias camadas
func TestCamadas(t *testing.T) {
	err := fmt.Errorf("salvando: %w", fmt.Errorf("conferindo: %w", ErroDeCampo{Campo: "cep"}))
	confira(t, "o campo de um erro embrulhado duas vezes", CampoComErro(err), "cep")
}

// O campo vem do ErroDeCampo, e não do texto da mensagem
func TestTextoDaMensagem(t *testing.T) {
	embrulhado := fmt.Errorf("salvando: %w (linha 3 da planilha)", ErroDeCampo{Campo: "cep"})
	confira(t, "o campo de um erro com texto depois do %w", CampoComErro(embrulhado), "cep")
	igual := errors.New("cadastro: campo vazio: nome")
	confira(t, "o campo de um errors.New com o mesmo texto, que não é um ErroDeCampo", CampoComErro(igual), "")
}

// Outro erro, e nenhum
func TestOutro(t *testing.T) {
	confira(t, "o campo de um erro qualquer", CampoComErro(errors.New("sem rede")), "")
	confira(t, "o campo de nil", CampoComErro(nil), "")
}

// O erro do email leva o mesmo prefixo
func TestMensagemDoEmail(t *testing.T) {
	err := Cadastrar("Ana", "")
	confira(t, `o erro de Cadastrar("Ana", "") existe`, err != nil, true)
	if err != nil {
		confira(t, "a mensagem", err.Error(), "cadastro: campo vazio: email")
	}
}
