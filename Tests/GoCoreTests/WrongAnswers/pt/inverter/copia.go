package main

// Monta uma slice nova e atribui à variável local: quem chamou não vê.
func Inverter(v []int) {
	nova := make([]int, 0, len(v))
	for i := len(v) - 1; i >= 0; i-- {
		nova = append(nova, v[i])
	}
	v = nova
	_ = v
}
