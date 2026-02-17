-- ============================================
-- PART 1: REFRESH STATISTICS AND DATA DISTRIBUTION
-- ============================================

-- -----------------------------------------------
-- 1. REFRESH STATISTICS
-- -----------------------------------------------
-- Update DB statistics for all tables
ANALYZE users;
ANALYZE posts;
ANALYZE cities;

-- -----------------------------------------------
-- 2. DISCOVER DATA DISTRIBUTION
-- -----------------------------------------------
-- Query pg_stats to get:
-- - Fraction of NULL values
-- - Average row width
-- - Number of distinct values

-- USERS TABLE
SELECT 
    tablename,
    attname,
    null_frac AS fraction_null,
    avg_width AS avg_row_width,
    n_distinct AS num_distinct_values
FROM pg_stats
WHERE tablename = 'users'
ORDER BY attname;

-- POSTS TABLE
SELECT 
    tablename,
    attname,
    null_frac AS fraction_null,
    avg_width AS avg_row_width,
    n_distinct AS num_distinct_values
FROM pg_stats
WHERE tablename = 'posts'
ORDER BY attname;

-- CITIES TABLE
SELECT 
    tablename,
    attname,
    null_frac AS fraction_null,
    avg_width AS avg_row_width,
    n_distinct AS num_distinct_values
FROM pg_stats
WHERE tablename = 'cities'
ORDER BY attname;

-- -----------------------------------------------
-- 3. AGE DISTRIBUTION ANALYSIS
-- -----------------------------------------------
-- Display most frequent values and their frequency for users.age
SELECT 
    n_distinct,
    array_to_string(most_common_vals, ' | ') AS most_common_values,
    array_to_string(most_common_freqs, ' | ') AS frequencies
FROM pg_stats
WHERE tablename = 'users' AND attname = 'age';

-- Count total users
SELECT COUNT(*) AS total_users FROM users;

-- Example: Count users aged 52 (or choose another age from the most common)
-- First, estimate from statistics, then verify with actual query
SELECT COUNT(*) AS users_aged_52 FROM users WHERE age = 52;

-- Try other ages to compare estimation vs reality
SELECT COUNT(*) AS users_aged_30 FROM users WHERE age = 30;
SELECT COUNT(*) AS users_aged_45 FROM users WHERE age = 45;

-- -----------------------------------------------
-- 4. MULTI-ATTRIBUTE CONDITIONS
-- -----------------------------------------------
-- Find the most common combination of age and city_id
SELECT 
    age, 
    city_id, 
    COUNT(*) AS count
FROM users
GROUP BY age, city_id
ORDER BY count DESC
LIMIT 10;

-- Example: Use statistics to estimate users with specific age AND city_id
-- Get statistics for age
SELECT 
    attname,
    n_distinct,
    most_common_vals,
    most_common_freqs
FROM pg_stats
WHERE tablename = 'users' AND attname = 'age';

-- Get statistics for city_id
SELECT 
    attname,
    n_distinct,
    most_common_vals,
    most_common_freqs
FROM pg_stats
WHERE tablename = 'users' AND attname = 'city_id';

-- Actual count for a specific combination (replace with your values)
-- Example: age = 35 AND city_id = 5000
SELECT COUNT(*) AS actual_count
FROM users
WHERE age = 35 AND city_id = 5000;

-- -----------------------------------------------
-- 5. CREATE MULTIVARIATE STATISTICS
-- -----------------------------------------------
-- Create statistics about joint distribution on age and city_id
CREATE STATISTICS stts (dependencies) ON age, city_id FROM users;
ANALYZE users;

-- Check the improvement in estimation
EXPLAIN ANALYZE 
SELECT COUNT(*) 
FROM users
WHERE age = 35 AND city_id = 5000;

-- Compare with estimation before creating statistics
-- The query planner should now provide better cardinality estimates
