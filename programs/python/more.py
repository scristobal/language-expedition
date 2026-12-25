words = ["tea", "jam", "honey", "marmalade"]

lengths = {word: len(word) for word in words}
long = [word for word in words if len(word) > 3]

print(lengths)
print("Long words:", ", ".join(long))
