-- ============================================
-- PART 2: QUERYING FASTER WITH INDEXES
-- ============================================

-- -----------------------------------------------
-- 1. INSERT MORE USERS (BASELINE)
-- -----------------------------------------------
-- Insert 100,000 random users and note the cost
EXPLAIN ANALYZE INSERT INTO users (name, age, city_id)
SELECT
  'user_'||g,
  (random()*60)::int + 10,              -- age 10..70
  1 + (random()*9999)::int              -- random city id 1..10000
FROM generate_series(1, 100000) g;

-- Note: Record the "Execution Time" shown in the output
-- This is the BASELINE insertion cost WITHOUT indexes

-- -----------------------------------------------
-- 2. QUERY WITHOUT INDEX (BASELINE)
-- -----------------------------------------------
-- Retrieve young users (age between 20 and 25) WITHOUT index
EXPLAIN ANALYZE 
SELECT * 
FROM users 
WHERE age BETWEEN 20 AND 25;

-- Note the execution plan:
-- - Should see "Seq Scan" (Sequential Scan)
-- - Record the "Execution Time"
-- - Record the "Planning Time"

-- Count how many young users exist
SELECT COUNT(*) AS young_users_count
FROM users 
WHERE age BETWEEN 20 AND 25;

-- -----------------------------------------------
-- 3. CREATE B-TREE INDEX ON AGE
-- -----------------------------------------------
-- Create index to speed up age-based queries
CREATE INDEX idx_users_age ON users(age);

-- Check index creation time
-- Verify index exists
SELECT 
    indexname, 
    indexdef 
FROM pg_indexes 
WHERE tablename = 'users';

-- -----------------------------------------------
-- 4. QUERY WITH INDEX
-- -----------------------------------------------
-- Retrieve young users AGAIN (now with index)
EXPLAIN ANALYZE 
SELECT * 
FROM users 
WHERE age BETWEEN 20 AND 25;

-- Note the execution plan:
-- - Should see "Index Scan" or "Bitmap Index Scan"
-- - Record the NEW "Execution Time"
-- - Compare with previous execution time
-- - Should see significant improvement!

-- -----------------------------------------------
-- 5. CHECK TABLE AND INDEX SIZES
-- -----------------------------------------------
-- Check the size of the users table and its indexes
SELECT 
    pg_size_pretty(pg_relation_size('public.users')) AS table_size,
    pg_size_pretty(pg_total_relation_size('public.users')) AS total_size_with_indexes;

-- Detailed view of all indexes
SELECT 
    schemaname,
    tablename,
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE tablename = 'users';

-- -----------------------------------------------
-- 6. INSERT WITH INDEX (COST ANALYSIS)
-- -----------------------------------------------
-- Insert 100,000 MORE users to see the insertion cost WITH index
EXPLAIN ANALYZE INSERT INTO users (name, age, city_id)
SELECT
  'user_'||g,
  (random()*60)::int + 10,
  1 + (random()*9999)::int
FROM generate_series(1, 100000) g;

-- Note: Compare this "Execution Time" with the baseline (step 1)
-- The index makes insertions slower because the index must be updated

-- Current total users count
SELECT COUNT(*) AS total_users FROM users;

-- -----------------------------------------------
-- 7. INDEX-ONLY SCAN (COVERING INDEX)
-- -----------------------------------------------
-- Current query that needs to access the table
EXPLAIN ANALYZE 
SELECT name
FROM users 
WHERE age BETWEEN 14 AND 18;

-- Note: This might use Index Scan but still needs table access to get 'name'

-- DROP the old index
DROP INDEX idx_users_age;

-- Create a COVERING INDEX that includes both age and name
-- This allows index-only scans
CREATE INDEX idx_users_age_name ON users(age, name);

-- OR use INCLUDE clause (PostgreSQL 11+)
-- CREATE INDEX idx_users_age_name ON users(age) INCLUDE (name);

-- Now run the query again
EXPLAIN ANALYZE 
SELECT name
FROM users 
WHERE age BETWEEN 14 AND 18;

-- Note: Should see "Index Only Scan" or better performance
-- The query can be answered entirely from the index without accessing the table

-- -----------------------------------------------
-- 8. COMPARISON SUMMARY
-- -----------------------------------------------
-- Summary query to see all indexes on users table
SELECT 
    indexname,
    indexdef,
    pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_indexes
JOIN pg_stat_user_indexes USING (indexname)
WHERE tablename = 'users';

-- VACUUM to update visibility map (important for index-only scans)
VACUUM ANALYZE users;

-- Test the index-only scan again after VACUUM
EXPLAIN ANALYZE 
SELECT name
FROM users 
WHERE age BETWEEN 14 AND 18;
