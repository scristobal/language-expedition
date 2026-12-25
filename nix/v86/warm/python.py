import collections, dataclasses, functools, itertools, json, math, random, re, datetime
@dataclasses.dataclass
class Item:
    name: str
    price: float
print(json.dumps([dataclasses.asdict(Item("bread", 3.5))]), math.pi, re.sub("a", "b", "aa"), f"{datetime.timedelta(1)}")
try:
    1 / 0
except ZeroDivisionError:
    import traceback
    traceback.print_exc()
