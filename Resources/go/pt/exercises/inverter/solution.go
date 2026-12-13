package main

// Inverter põe os elementos de v na ordem contrária, na própria slice.
func Inverter(v []int) {
	for i, j := 0, len(v)-1; i < j; i, j = i+1, j-1 {
		v[i], v[j] = v[j], v[i]
	}
}
