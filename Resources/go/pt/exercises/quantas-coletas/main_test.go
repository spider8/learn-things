package main

import "testing"

// O exemplo do capítulo: 8 vivos, 2 de raízes, alvo de 18
func TestExemplo(t *testing.T) {
	confira(t, "Coletas(100, 8, 2, 100)", Coletas(100, 8, 2, 100), 10)
}

// Com o GOGC dobrado, metade das coletas
func TestDobrado(t *testing.T) {
	confira(t, "Coletas(100, 8, 2, 200)", Coletas(100, 8, 2, 200), 5)
	confira(t, "Coletas(100, 8, 2, 50)", Coletas(100, 8, 2, 50), 20)
}

// Quem mantém mais coisa viva coleta menos vezes
func TestMaisVivo(t *testing.T) {
	confira(t, "Coletas(100, 48, 2, 100)", Coletas(100, 48, 2, 100), 2)
}

// Quase chegou ao alvo, mas não chegou
func TestSobra(t *testing.T) {
	confira(t, "Coletas(19, 8, 2, 100)", Coletas(19, 8, 2, 100), 1)
	confira(t, "Coletas(9, 8, 2, 100)", Coletas(9, 8, 2, 100), 0)
}

// Desligado
func TestDesligado(t *testing.T) {
	confira(t, "Coletas(100, 8, 2, -1)", Coletas(100, 8, 2, -1), 0)
	confira(t, "Coletas(100, 8, 2, -100)", Coletas(100, 8, 2, -100), 0)
}
