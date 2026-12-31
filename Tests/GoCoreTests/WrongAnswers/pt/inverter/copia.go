package main

// Monta uma slice nova e atribui à variável local: quem chamou não vê.
func Reverse(v []int) {
	reversed := make([]int, 0, len(v))
	for i := len(v) - 1; i >= 0; i-- {
		reversed = append(reversed, v[i])
	}
	v = reversed
	_ = v
}
