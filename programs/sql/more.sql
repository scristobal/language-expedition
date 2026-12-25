CREATE TABLE orders (day TEXT, item TEXT, price INTEGER);

INSERT INTO orders VALUES
  ('Monday', 'tea', 2),
  ('Monday', 'cake', 4),
  ('Tuesday', 'tea', 2),
  ('Friday', 'coffee', 3),
  ('Friday', 'cake', 4);

SELECT day, count(*) AS orders, sum(price) AS total
FROM orders
GROUP BY day
ORDER BY total DESC;
