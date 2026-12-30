package main

import "testing"

// Ligar
func TestCom(t *testing.T) {
	p := Ler.Com(Executar)
	confira(t, "Ler.Com(Executar).Tem(Executar)", p.Tem(Executar), true)
	confira(t, "Ler.Com(Executar).Tem(Escrever)", p.Tem(Escrever), false)
	confira(t, "ligar duas vezes não muda", p.Com(Executar), p)
}

// Desligar
func TestSem(t *testing.T) {
	p := Ler | Escrever | Executar
	p = p.Sem(Escrever)
	confira(t, "depois de Sem(Escrever), Tem(Escrever)", p.Tem(Escrever), false)
	confira(t, "depois de Sem(Escrever), Tem(Ler)", p.Tem(Ler), true)
	confira(t, "desligar o que já está desligado", Ler.Sem(Executar), Ler)
}

// Tem exige todas
func TestTemTodas(t *testing.T) {
	p := Ler | Escrever
	confira(t, "(Ler|Escrever).Tem(Ler|Escrever)", p.Tem(Ler|Escrever), true)
	confira(t, "(Ler|Escrever).Tem(Ler|Executar)", p.Tem(Ler|Executar), false)
}

// Várias de uma vez, com uma parte já ligada
func TestVariasDeUmaVez(t *testing.T) {
	confira(t, "Ler.Com(Ler|Escrever)", Ler.Com(Ler|Escrever), Ler|Escrever)
	confira(t, "Ler.Sem(Ler|Escrever)", Ler.Sem(Ler|Escrever), 0)
}
