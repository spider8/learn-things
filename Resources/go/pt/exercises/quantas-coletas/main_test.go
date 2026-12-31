package main

import "testing"

// O exemplo do capítulo: 8 vivos, 2 de raízes, alvo de 18
func TestExample(t *testing.T) {
	check(t, "Collections(100, 8, 2, 100)", Collections(100, 8, 2, 100), 10)
}

// Com o GOGC dobrado, metade das coletas
func TestDoubled(t *testing.T) {
	check(t, "Collections(100, 8, 2, 200)", Collections(100, 8, 2, 200), 5)
	check(t, "Collections(100, 8, 2, 50)", Collections(100, 8, 2, 50), 20)
}

// Quem mantém mais coisa viva coleta menos vezes
func TestMoreLive(t *testing.T) {
	check(t, "Collections(100, 48, 2, 100)", Collections(100, 48, 2, 100), 2)
}

// Quase chegou ao alvo, mas não chegou
func TestLeftover(t *testing.T) {
	check(t, "Collections(19, 8, 2, 100)", Collections(19, 8, 2, 100), 1)
	check(t, "Collections(9, 8, 2, 100)", Collections(9, 8, 2, 100), 0)
}

// Desligado
func TestOff(t *testing.T) {
	check(t, "Collections(100, 8, 2, -1)", Collections(100, 8, 2, -1), 0)
	check(t, "Collections(100, 8, 2, -100)", Collections(100, 8, 2, -100), 0)
}
