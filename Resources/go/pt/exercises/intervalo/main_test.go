package main

import "testing"

var (
	morning  = Interval{Start: 540, End: 600} // 9h às 10h
	coffee   = Interval{Start: 570, End: 585} // 9h30 às 9h45
	next     = Interval{Start: 600, End: 660} // 10h às 11h
	lunch    = Interval{Start: 720, End: 780} // 12h às 13h
	crossing = Interval{Start: 580, End: 620} // 9h40 às 10h20
	empty    = Interval{Start: 570, End: 570} // 9h30 às 9h30, nenhum minuto
)

// Das 9h às 10h são 60 minutos
func TestDuration(t *testing.T) {
	check(t, "morning.Duration()", morning.Duration(), 60)
	check(t, "coffee.Duration()", coffee.Duration(), 15)
}

// Um intervalo que avança sobre o outro
func TestCrossing(t *testing.T) {
	check(t, "morning.Overlaps(crossing)", morning.Overlaps(crossing), true)
	check(t, "crossing.Overlaps(morning)", crossing.Overlaps(morning), true)
}

// Um intervalo inteiro dentro do outro
func TestInside(t *testing.T) {
	check(t, "morning.Overlaps(coffee)", morning.Overlaps(coffee), true)
	check(t, "coffee.Overlaps(morning)", coffee.Overlaps(morning), true)
}

// Terminar quando o outro começa não é cruzar
func TestTouching(t *testing.T) {
	check(t, "morning.Overlaps(next)", morning.Overlaps(next), false)
	check(t, "next.Overlaps(morning)", next.Overlaps(morning), false)
}

// Longe um do outro
func TestApart(t *testing.T) {
	check(t, "morning.Overlaps(lunch)", morning.Overlaps(lunch), false)
	check(t, "lunch.Overlaps(morning)", lunch.Overlaps(morning), false)
}

// Um intervalo sem nenhum minuto não cruza com nada
func TestEmpty(t *testing.T) {
	check(t, "morning.Overlaps(empty)", morning.Overlaps(empty), false)
	check(t, "empty.Overlaps(morning)", empty.Overlaps(morning), false)
}

// O mesmo horário, ou o mesmo começo
func TestSameStart(t *testing.T) {
	check(t, "morning.Overlaps(morning)", morning.Overlaps(morning), true)
	long := Interval{Start: 540, End: 660} // 9h às 11h
	check(t, "morning.Overlaps(long)", morning.Overlaps(long), true)
	check(t, "long.Overlaps(morning)", long.Overlaps(morning), true)
}
