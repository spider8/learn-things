package main

import "fmt"

// Day é um dia da semana.
type Day int

const (
	Sunday Day = iota
	Monday
	Tuesday
	Wednesday
	Thursday
	Friday
	Saturday
)

var names = []string{"domingo", "segunda", "terca", "quarta", "quinta", "sexta", "sabado"}

// String devolve o nome do dia, ou Day(n) para um valor fora da lista.
func (d Day) String() string {
	if d < 0 || int(d) >= len(names) {
		return fmt.Sprintf("Day(%d)", int(d))
	}
	return names[d]
}
