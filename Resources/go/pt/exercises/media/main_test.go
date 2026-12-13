package main

import "testing"

// Uma média exata
func TestExata(t *testing.T) {
	confira(t, "MediaDeTres(6, 7, 8)", MediaDeTres(6, 7, 8), 7.0)
}

// As casas decimais não se perdem
func TestComDecimais(t *testing.T) {
	confira(t, "MediaDeTres(7, 8, 10)", MediaDeTres(7, 8, 10), 25.0/3)
}

// Meio ponto também conta
func TestMeioPonto(t *testing.T) {
	confira(t, "MediaDeTres(1, 2, 2)", MediaDeTres(1, 2, 2), 5.0/3)
}
