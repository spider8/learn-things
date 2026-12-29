package main

import (
	"slices"
	"testing"
	"time"
)

func channelWith(values ...int) chan int {
	c := make(chan int, len(values))
	for _, v := range values {
		c <- v
	}
	return c
}

// read receives a value, or says what happened instead.
func read(t *testing.T, c <-chan int) (int, bool) {
	t.Helper()
	select {
	case v, ok := <-c:
		return v, ok
	case <-time.After(500 * time.Millisecond):
		t.Fatal("nothing came out in half a second")
		return 0, false
	}
}

// Everything that goes in comes out, and the output closes
func TestEverything(t *testing.T) {
	a, b := channelWith(1, 2, 3), channelWith(10, 20)
	close(a)
	close(b)
	out := Merge(a, b)
	var got []int
	for {
		v, ok := read(t, out)
		if !ok {
			break
		}
		got = append(got, v)
	}
	slices.Sort(got)
	check(t, "the values, in increasing order", got, []int{1, 2, 3, 10, 20})
}

// A silent channel doesn't hold up the other
func TestSilent(t *testing.T) {
	silent := make(chan int)
	out := Merge(silent, channelWith(7))
	v, ok := read(t, out)
	check(t, "the value from b, with a silent", v, 7)
	check(t, "the output is still open", ok, true)

	out = Merge(channelWith(8), silent)
	v, _ = read(t, out)
	check(t, "the value from a, with b silent", v, 8)
}

// One closes first, and the other goes on
func TestOneClosesFirst(t *testing.T) {
	a, b := make(chan int), make(chan int)
	out := Merge(a, b)
	close(a)
	select {
	case v, ok := <-out:
		if ok {
			t.Fatalf("a was closed empty, and the output delivered %d", v)
		}
		t.Fatal("the output closed with b still open")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { b <- 5; close(b) }()
	v, _ := read(t, out)
	check(t, "the value from b after a is done", v, 5)
	_, ok := read(t, out)
	check(t, "the output open after both are done", ok, false)
}

// The same, with b closing before a
func TestTheOtherClosesFirst(t *testing.T) {
	a, b := make(chan int), make(chan int)
	out := Merge(a, b)
	close(b)
	select {
	case v, ok := <-out:
		if ok {
			t.Fatalf("b was closed empty, and the output delivered %d", v)
		}
		t.Fatal("the output closed with a still open")
	case <-time.After(50 * time.Millisecond):
	}
	go func() { a <- 6; close(a) }()
	v, _ := read(t, out)
	check(t, "the value from a after b is done", v, 6)
	_, ok := read(t, out)
	check(t, "the output open after both are done", ok, false)
}
