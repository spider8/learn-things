package main

// Começa o maior em zero: erra quando todos são negativos.
func Maior(v []int) (int, bool) {
	if len(v) == 0 {
		return 0, false
	}
	maior := 0
	for _, n := range v {
		if n > maior {
			maior = n
		}
	}
	return maior, true
}
