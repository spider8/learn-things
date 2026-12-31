package main

import "testing"

// O 1 já chegou
func TestOne(t *testing.T) {
	check(t, "Steps(1)", Steps(1), 0)
}

// 6, 3, 10, 5, 16, 8, 4, 2, 1
func TestSix(t *testing.T) {
	check(t, "Steps(6)", Steps(6), 8)
}

// Uma potência de 2 só divide
func TestPowerOfTwo(t *testing.T) {
	check(t, "Steps(64)", Steps(64), 6)
}

// O 27 sobe muito antes de descer
func TestTwentySeven(t *testing.T) {
	check(t, "Steps(27)", Steps(27), 111)
}

// Zero e negativos não dão passo nenhum
func TestBelowTwo(t *testing.T) {
	check(t, "Steps(0)", Steps(0), 0)
	check(t, "Steps(-4)", Steps(-4), 0)
}
