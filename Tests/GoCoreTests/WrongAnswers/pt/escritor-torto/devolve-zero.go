package main

import "fmt"

type Meter struct{ Bytes int }

func (m *Meter) Write(p []byte) (int, error) {
	m.Bytes += len(p)
	return 0, nil
}

func Width(name string, price float64) int {
	var m Meter
	fmt.Fprintf(&m, "%s: R$ %.2f", name, price)
	return m.Bytes
}
