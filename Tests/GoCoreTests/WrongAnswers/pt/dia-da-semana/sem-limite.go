package main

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

// Não confere o intervalo: Day(9) é um pânico.
func (d Day) String() string {
	return names[d]
}
