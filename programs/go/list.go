package main

import "fmt"

type item struct {
	name  string
	price int
}

func main() {
	items := []item{{"bread", 3}, {"milk", 2}, {"apples", 4}}
	total := 0

	for _, i := range items {
		fmt.Printf("%s: %d\n", i.name, i.price)
		total += i.price
	}

	fmt.Println("Total:", total)
}
