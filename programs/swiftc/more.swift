let prices = ["bread": 3, "milk": 2]

// The list may not have it, so the price is an Int? and not an Int.
if let price = prices["honey"] {
    print("Honey costs \(price).")
} else {
    print("There is no honey.")
}

let milk: Int = prices["milk"] ?? 0
print("Two bottles of milk cost \(milk * 2).")
