-- ============================================
-- STEP-BY-STEP: FULL-TEXT SEARCH WITH GIN INDEX
-- ============================================
-- DIFFICULTY LEVEL: Junior (explained line by line)

-- -----------------------------------------------
-- STEP 1: CHECK THE POSTS TABLE CONTENT
-- -----------------------------------------------
-- First, let's see what data we have in the posts table
SELECT * FROM posts LIMIT 5;

-- WHAT IT DOES: Shows the first 5 posts
-- WHY: To understand what kind of text data we're working with
-- EXPECTED RESULT: You'll see posts with content like "lorem ipsum post 123" and tags like ['tag10', 'tag25']


-- Check how many posts we have
SELECT COUNT(*) AS total_posts FROM posts;

-- WHAT IT DOES: Counts all posts in the table
-- WHY: To know the size of our dataset
-- EXPECTED RESULT: Around 400,000 posts


-- -----------------------------------------------
-- STEP 2: SEARCH WITHOUT FULL-TEXT INDEX (BASELINE)
-- -----------------------------------------------
-- Try to search for posts containing "666" using LIKE (slow method)
EXPLAIN ANALYZE
SELECT id, content 
FROM posts 
WHERE content LIKE '%666%';

-- WHAT IT DOES: Searches for "666" anywhere in the content using pattern matching
-- WHY: This is the SLOW way - PostgreSQL must read EVERY row
-- EXPECTED RESULT: 
--   - Seq Scan (Sequential Scan) - reads the entire table
--   - Execution Time: probably 100-500+ ms
-- NOTE: Write down this execution time!


-- -----------------------------------------------
-- STEP 3: CREATE A FULL-TEXT SEARCH COLUMN
-- -----------------------------------------------
-- Add a new column to store the full-text search vector
ALTER TABLE posts ADD COLUMN textvec tsvector;

-- WHAT IT DOES: Adds a new column called "textvec" of type tsvector
-- WHY: tsvector is a special PostgreSQL data type optimized for text search
--      It stores a sorted list of distinct words (lexemes)
-- EXPECTED RESULT: "ALTER TABLE" success message


-- -----------------------------------------------
-- STEP 4: POPULATE THE FULL-TEXT SEARCH COLUMN
-- -----------------------------------------------
-- Fill the textvec column with processed text from content
UPDATE posts SET textvec = to_tsvector('english', content);

-- WHAT IT DOES: Converts the content text into a searchable format
-- WHY: to_tsvector() processes the text:
--      - Removes common words (the, a, an, etc.)
--      - Converts words to their base form (running → run)
--      - Stores positions of words for ranking
-- EXPECTED RESULT: "UPDATE 400000" (all rows updated)
-- NOTE: This might take 5-10 seconds


-- Check what a tsvector looks like
SELECT id, content, textvec FROM posts LIMIT 3;

-- WHAT IT DOES: Shows how the text was converted
-- WHY: To understand the difference between original text and tsvector
-- EXPECTED RESULT: You'll see something like 'ipsum':2 'lorem':1 'post':3 '123':4


-- -----------------------------------------------
-- STEP 5: CREATE THE GIN INDEX
-- -----------------------------------------------
-- Create a GIN (Generalized Inverted Index) on the textvec column
CREATE INDEX idx_posts_textvec ON posts USING gin (textvec);

-- WHAT IT DOES: Creates a special index optimized for full-text search
-- WHY: GIN index is perfect for searching through lists of words
--      It's like a book index - you can jump to the right page instantly
-- EXPECTED RESULT: "CREATE INDEX" success message
-- NOTE: This might take 10-20 seconds to build


-- -----------------------------------------------
-- STEP 6: UPDATE STATISTICS
-- -----------------------------------------------
-- Tell PostgreSQL to analyze the new index
ANALYZE posts;

-- WHAT IT DOES: Updates PostgreSQL's internal statistics
-- WHY: So the query planner knows the index exists and can use it
-- EXPECTED RESULT: "ANALYZE" success message


-- -----------------------------------------------
-- STEP 7: SEARCH WITH FULL-TEXT INDEX (FAST!)
-- -----------------------------------------------
-- Now search using the full-text search operator @@
EXPLAIN ANALYZE
SELECT id FROM posts WHERE textvec @@ to_tsquery('666');

-- WHAT IT DOES: Searches for "666" using the GIN index
-- WHY: The @@ operator uses the index for FAST searching
-- EXPECTED RESULT:
--   - Bitmap Heap Scan + Bitmap Index Scan (uses the GIN index!)
--   - Execution Time: probably 1-10 ms (MUCH faster!)
-- NOTE: Write down this execution time and compare with Step 2!


-- -----------------------------------------------
-- STEP 8: MORE EXAMPLES OF FULL-TEXT SEARCH
-- -----------------------------------------------

-- Example 1: Search for a word that appears in "lorem ipsum"
EXPLAIN ANALYZE
SELECT id, content 
FROM posts 
WHERE textvec @@ to_tsquery('lorem');

-- WHAT IT DOES: Finds all posts containing the word "lorem"
-- EXPECTED RESULT: Very fast execution using the GIN index


-- Example 2: Search for multiple words (AND condition)
EXPLAIN ANALYZE
SELECT id, content 
FROM posts 
WHERE textvec @@ to_tsquery('lorem & ipsum');

-- WHAT IT DOES: Finds posts containing BOTH "lorem" AND "ipsum"
-- WHY: The & operator means AND
-- EXPECTED RESULT: Fewer results than searching for just "lorem"


-- Example 3: Search for either word (OR condition)
EXPLAIN ANALYZE
SELECT id, content 
FROM posts 
WHERE textvec @@ to_tsquery('lorem | ipsum');

-- WHAT IT DOES: Finds posts containing "lorem" OR "ipsum" (or both)
-- WHY: The | operator means OR
-- EXPECTED RESULT: More results than AND


-- Example 4: Search with ranking (most relevant first)
EXPLAIN ANALYZE
SELECT 
    id, 
    content,
    ts_rank(textvec, to_tsquery('post')) AS relevance_score
FROM posts 
WHERE textvec @@ to_tsquery('post')
ORDER BY relevance_score DESC
LIMIT 10;

-- WHAT IT DOES: Finds posts with "post" and ranks them by relevance
-- WHY: ts_rank() calculates how relevant each result is
-- EXPECTED RESULT: Top 10 most relevant posts, sorted by score


-- -----------------------------------------------
-- STEP 9: COMPARE PERFORMANCE
-- -----------------------------------------------

-- A) OLD WAY (LIKE operator - SLOW)
EXPLAIN ANALYZE
SELECT COUNT(*) 
FROM posts 
WHERE content LIKE '%post%';

-- EXPECTED: Sequential Scan, slow


-- B) NEW WAY (Full-text search - FAST)
EXPLAIN ANALYZE
SELECT COUNT(*) 
FROM posts 
WHERE textvec @@ to_tsquery('post');

-- EXPECTED: Bitmap Index Scan with GIN, much faster!


-- -----------------------------------------------
-- STEP 10: CHECK INDEX SIZE
-- -----------------------------------------------
-- See how much space the GIN index uses
SELECT 
    indexname,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE indexname = 'idx_posts_textvec';

-- WHAT IT DOES: Shows the size of the full-text index
-- WHY: To understand the trade-off (speed vs disk space)
-- EXPECTED RESULT: Probably 10-20 MB


-- -----------------------------------------------
-- QUERY EXECUTION PLAN ANALYSIS
-- -----------------------------------------------
-- Let's analyze the query execution plan for: 
-- SELECT id FROM posts WHERE textvec @@ to_tsquery('666');

-- EXPECTED PLAN COMPONENTS:

-- 1. Bitmap Index Scan on idx_posts_textvec
--    - WHAT: PostgreSQL scans the GIN index
--    - WHY: The index quickly finds which pages contain "666"
--    - COST: Very low (just reading the index)

-- 2. Bitmap Heap Scan on posts
--    - WHAT: Reads the actual table pages
--    - WHY: To retrieve the id values
--    - COST: Higher than index scan, but only reads matching pages

-- 3. Recheck Cond: (textvec @@ to_tsquery('666'::text))
--    - WHAT: Double-checks the condition on the actual rows
--    - WHY: Bitmap can have false positives at page level

-- PERFORMANCE:
-- - Planning Time: ~0.1-0.5 ms (time to create the plan)
-- - Execution Time: ~1-10 ms (actual query execution)
-- - Rows: Depends on how many posts contain "666"

-- COMPARISON:
-- Without index (LIKE): 100-500 ms
-- With GIN index (@@): 1-10 ms
-- SPEEDUP: 10-50x faster!


-- -----------------------------------------------
-- SUMMARY: WHAT WE LEARNED
-- -----------------------------------------------
/*
1. WHAT IS FULL-TEXT SEARCH?
   - A way to search text content efficiently
   - Much faster than LIKE '%word%'

2. WHY USE tsvector?
   - Preprocesses text (removes noise, stems words)
   - Optimized for searching

3. WHY USE GIN INDEX?
   - Perfect for searching multiple values (words)
   - Like an inverted index in a book
   - Trades disk space for speed

4. WHEN TO USE IT?
   - Searching through articles, posts, comments
   - When you need to find specific words or phrases
   - When LIKE queries are too slow

5. TRADE-OFFS:
   ✅ PROS: Much faster searches
   ❌ CONS: Extra disk space, slower inserts/updates
*/
