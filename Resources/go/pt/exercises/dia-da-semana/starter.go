package main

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

// String devolve o nome do dia, ou Day(n) para um valor fora da lista.
func (d Day) String() string {
	return ""
}
