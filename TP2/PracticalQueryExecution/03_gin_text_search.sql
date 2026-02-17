-- ============================================
-- PART 3: GIN INDEXES FOR TEXT AND ARRAY SEARCH
-- ============================================

-- -----------------------------------------------
-- 1. TEXT SEARCH WITHOUT INDEX (BASELINE)
-- -----------------------------------------------
-- Search for posts containing specific text
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content LIKE '%post 500%';

-- Note: Should see Sequential Scan
-- Record execution time

-- Try with ILIKE (case-insensitive)
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content ILIKE '%lorem%';

-- -----------------------------------------------
-- 2. ARRAY SEARCH WITHOUT INDEX
-- -----------------------------------------------
-- Search posts with a specific tag
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE 'tag25' = ANY(tags);

-- Note execution time and plan

-- Search for posts containing multiple tags
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE tags @> ARRAY['tag10', 'tag20'];

-- -----------------------------------------------
-- 3. CREATE GIN INDEX FOR TEXT SEARCH
-- -----------------------------------------------
-- Install pg_trgm extension for trigram text search
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Create GIN index for text search using trigrams
CREATE INDEX idx_posts_content_gin ON posts USING gin(content gin_trgm_ops);

-- Test text search WITH GIN index
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content LIKE '%post 500%';

-- Test case-insensitive search
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content ILIKE '%lorem%';

-- Note: Should see "Bitmap Index Scan" using GIN index
-- Compare execution time with baseline

-- -----------------------------------------------
-- 4. CREATE GIN INDEX FOR ARRAY SEARCH
-- -----------------------------------------------
-- Create GIN index on tags array column
CREATE INDEX idx_posts_tags_gin ON posts USING gin(tags);

-- Test array search WITH GIN index
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE 'tag25' = ANY(tags);

-- Test array containment with GIN index
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE tags @> ARRAY['tag10', 'tag20'];

-- More complex array queries
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE tags && ARRAY['tag5', 'tag15', 'tag25'];  -- Overlaps

-- -----------------------------------------------
-- 5. FULL TEXT SEARCH
-- -----------------------------------------------
-- Create a tsvector column for better full-text search
ALTER TABLE posts ADD COLUMN content_tsv tsvector;

-- Populate the tsvector column
UPDATE posts SET content_tsv = to_tsvector('english', content);

-- Create GIN index on tsvector
CREATE INDEX idx_posts_content_tsv ON posts USING gin(content_tsv);

-- Full-text search queries
EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content_tsv @@ to_tsquery('english', 'lorem & ipsum');

EXPLAIN ANALYZE 
SELECT * 
FROM posts 
WHERE content_tsv @@ to_tsquery('english', 'post & lorem');

-- Ranked search results
EXPLAIN ANALYZE 
SELECT 
    id,
    user_id,
    content,
    ts_rank(content_tsv, to_tsquery('english', 'lorem')) AS rank
FROM posts 
WHERE content_tsv @@ to_tsquery('english', 'lorem')
ORDER BY rank DESC
LIMIT 20;

-- -----------------------------------------------
-- 6. CHECK GIN INDEX SIZES
-- -----------------------------------------------
-- Check sizes of all indexes on posts table
SELECT 
    schemaname,
    tablename,
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE tablename = 'posts';

-- Total size of posts table
SELECT 
    pg_size_pretty(pg_relation_size('public.posts')) AS table_size,
    pg_size_pretty(pg_total_relation_size('public.posts')) AS total_size_with_indexes;

-- -----------------------------------------------
-- 7. COMPARISON: BTREE vs GIN
-- -----------------------------------------------
-- GIN is excellent for:
-- - Full-text search
-- - Array containment (@>, &&, etc.)
-- - JSONB queries
-- - Multiple value lookups

-- BTREE is better for:
-- - Equality and range queries
-- - Sorting
-- - Single-value lookups

-- Try creating a BTREE index on tags (will fail or be inefficient)
-- CREATE INDEX idx_posts_tags_btree ON posts USING btree(tags); -- Not suitable

-- -----------------------------------------------
-- 8. HASH INDEX (BONUS)
-- -----------------------------------------------
-- Hash indexes are good for equality comparisons only
CREATE INDEX idx_users_name_hash ON users USING hash(name);

-- Test hash index
EXPLAIN ANALYZE 
SELECT * 
FROM users 
WHERE name = 'user_50000';

-- Compare with BTREE index
CREATE INDEX idx_users_name_btree ON users USING btree(name);

EXPLAIN ANALYZE 
SELECT * 
FROM users 
WHERE name = 'user_50000';

-- Hash index limitations: no range queries
EXPLAIN ANALYZE 
SELECT * 
FROM users 
WHERE name > 'user_50000' AND name < 'user_51000';

-- Note: BTREE will be used, not HASH

-- -----------------------------------------------
-- 9. LIST ALL INDEXES IN DATABASE
-- -----------------------------------------------
SELECT 
    schemaname,
    tablename,
    indexname,
    indexdef,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_indexes
LEFT JOIN pg_stat_user_indexes USING (schemaname, tablename, indexname)
WHERE schemaname = 'public'
ORDER BY tablename, indexname;
