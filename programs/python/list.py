items = [("bread", 3), ("milk", 2), ("apples", 4)]

for name, price in items:
    print(f"{name}: {price}")

print("Total:", sum(price for _, price in items))
