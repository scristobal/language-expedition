CREATE TABLE items (name TEXT, price INTEGER);

INSERT INTO items VALUES
  ('bread', 3),
  ('milk', 2),
  ('apples', 4);

SELECT name, price FROM items;

SELECT sum(price) AS total FROM items;
