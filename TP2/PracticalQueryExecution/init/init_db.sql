-- 1. Create schema and tables

DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS cities;
DROP TABLE IF EXISTS posts;

CREATE TABLE cities (
  id serial PRIMARY KEY,
  name text
);

CREATE TABLE users (
  id serial PRIMARY KEY,
  name text,
  age int,
  city_id int REFERENCES cities(id)
);

-- A posts table for text / GIN demo
CREATE TABLE posts (
  id serial PRIMARY KEY,
  user_id int REFERENCES users(id),
  content text,
  tags text[]  -- array for GIN demo
);


-- 2. Populate cities (10,000)
INSERT INTO cities (name)
SELECT 'city_' || g
FROM generate_series(1, 10000) g;

-- 3. Populate users (1,000,000) — reduce to 200k in constrained envs
INSERT INTO users (name, age, city_id)
SELECT
  'user_'||g,
  (random()*60)::int + 10,              -- age 10..70
  1 + (random()*9999)::int              -- random city id 1..10000
FROM generate_series(1, 1000000) g;     -- change to 200000 if needed

-- 4. Populate posts (400k) with repeated words & tags
INSERT INTO posts (user_id, content, tags)
SELECT
  (random()*1000000)::int + 1,
  'lorem ipsum post ' || ((random()*1000)::int),
  ARRAY['tag' || ((random()*50)::int), 'tag' || ((random()*50)::int)]
FROM generate_series(1, 400000) g;