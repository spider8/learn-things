package main

func Maior(v []int) (int, bool) {
	if v == nil {
		return 0, false
	}
	maior := v[0]
	for _, n := range v {
		if n > maior {
			maior = n
		}
	}
	return maior, true
}
