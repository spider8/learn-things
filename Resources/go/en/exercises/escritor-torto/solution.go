package main

import "fmt"

// Meter counts the bytes written to it, without keeping any.
type Meter struct{ Bytes int }

func (m *Meter) Write(p []byte) (int, error) {
	m.Bytes += len(p)
	return len(p), nil
}

// Width says how many bytes the line of a product takes.
func Width(name string, price float64) int {
	var m Meter
	fmt.Fprintf(&m, "%s: $ %.2f", name, price)
	return m.Bytes
}
