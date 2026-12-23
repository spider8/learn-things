package main

func Inverter(v []int) {
	r := make([]int, len(v))
	for i, n := range v {
		r[len(v)-1-i] = n
	}
	copy(v, r)
}
