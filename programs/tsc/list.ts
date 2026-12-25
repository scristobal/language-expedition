type Item = { name: string; price: number };

const items: Item[] = [
  { name: "bread", price: 3 },
  { name: "milk", price: 2 },
  { name: "apples", price: 4 },
];

for (const { name, price } of items) {
  console.log(`${name}: ${price}`);
}

const total = items.reduce((sum, item) => sum + item.price, 0);
console.log(`Total: ${total}`);
