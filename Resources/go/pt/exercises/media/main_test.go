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

// Outra média quebrada
func TestOutraQuebrada(t *testing.T) {
	confira(t, "MediaDeTres(2, 3, 3)", MediaDeTres(2, 3, 3), 8.0/3)
}
