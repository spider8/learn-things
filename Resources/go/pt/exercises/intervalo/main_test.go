package main

import "testing"

var (
	manha    = Intervalo{Inicio: 540, Fim: 600} // 9h às 10h
	cafe     = Intervalo{Inicio: 570, Fim: 585} // 9h30 às 9h45
	seguinte = Intervalo{Inicio: 600, Fim: 660} // 10h às 11h
	almoco   = Intervalo{Inicio: 720, Fim: 780} // 12h às 13h
	cruza    = Intervalo{Inicio: 580, Fim: 620} // 9h40 às 10h20
	vazio    = Intervalo{Inicio: 570, Fim: 570} // 9h30 às 9h30, nenhum minuto
)

// Das 9h às 10h são 60 minutos
func TestDuracao(t *testing.T) {
	confira(t, "manha.Duracao()", manha.Duracao(), 60)
	confira(t, "cafe.Duracao()", cafe.Duracao(), 15)
}

// Um intervalo que avança sobre o outro
func TestCruzam(t *testing.T) {
	confira(t, "manha.Sobrepoe(cruza)", manha.Sobrepoe(cruza), true)
	confira(t, "cruza.Sobrepoe(manha)", cruza.Sobrepoe(manha), true)
}

// Um intervalo inteiro dentro do outro
func TestDentro(t *testing.T) {
	confira(t, "manha.Sobrepoe(cafe)", manha.Sobrepoe(cafe), true)
	confira(t, "cafe.Sobrepoe(manha)", cafe.Sobrepoe(manha), true)
}

// Terminar quando o outro começa não é cruzar
func TestEncostados(t *testing.T) {
	confira(t, "manha.Sobrepoe(seguinte)", manha.Sobrepoe(seguinte), false)
	confira(t, "seguinte.Sobrepoe(manha)", seguinte.Sobrepoe(manha), false)
}

// Longe um do outro
func TestSeparados(t *testing.T) {
	confira(t, "manha.Sobrepoe(almoco)", manha.Sobrepoe(almoco), false)
	confira(t, "almoco.Sobrepoe(manha)", almoco.Sobrepoe(manha), false)
}

// Um intervalo sem nenhum minuto não cruza com nada
func TestVazio(t *testing.T) {
	confira(t, "manha.Sobrepoe(vazio)", manha.Sobrepoe(vazio), false)
	confira(t, "vazio.Sobrepoe(manha)", vazio.Sobrepoe(manha), false)
}

// O mesmo horário, ou o mesmo começo
func TestMesmoComeco(t *testing.T) {
	confira(t, "manha.Sobrepoe(manha)", manha.Sobrepoe(manha), true)
	longa := Intervalo{Inicio: 540, Fim: 660} // 9h às 11h
	confira(t, "manha.Sobrepoe(longa)", manha.Sobrepoe(longa), true)
	confira(t, "longa.Sobrepoe(manha)", longa.Sobrepoe(manha), true)
}
