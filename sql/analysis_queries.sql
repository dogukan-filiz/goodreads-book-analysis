-- Analysis queries for the goodbooks-10k dataset (SQLite).
-- Each block starts with "-- name: <query_name>" so Python can run them one by one.
-- Run all of them with:  python src/run_queries.py


-- name: create_books_clean
-- A cleaned view of the books table that every other query builds on.
DROP VIEW IF EXISTS books_clean;
CREATE VIEW books_clean AS
SELECT
    b.book_id,
    b.goodreads_book_id,
    b.title,
    -- Keep only the first listed author: "J.K. Rowling, Mary GrandPré" -> "J.K. Rowling"
    CASE
        WHEN instr(b.authors, ',') > 0 THEN trim(substr(b.authors, 1, instr(b.authors, ',') - 1))
        ELSE trim(b.authors)
    END AS author,
    CAST(b.original_publication_year AS INTEGER) AS pub_year,
    b.average_rating,
    b.ratings_count,
    -- Goodreads writes series info into the title: "Twilight (Twilight, #1)"
    CASE WHEN b.title LIKE '%(%#%)%' THEN 1 ELSE 0 END AS is_series,
    -- Position in the series: the number after '#' ("#1" -> 1, "#1-3" -> 1)
    CASE
        WHEN b.title LIKE '%(%#%)%' THEN CAST(substr(b.title, instr(b.title, '#') + 1) AS INTEGER)
    END AS series_number,
    -- 0 pages is a data error, treat it as missing
    NULLIF(p.num_pages, 0) AS num_pages
FROM books AS b
LEFT JOIN book_pages AS p ON p.goodreads_book_id = b.goodreads_book_id;


-- name: q1_rating_by_page_length
-- Q1: Do longer books get higher ratings?
-- Split books into 4 equal-sized groups by page count (NTILE) and compare average ratings.
WITH ranked AS (
    SELECT
        num_pages,
        average_rating,
        NTILE(4) OVER (ORDER BY num_pages) AS page_quartile
    FROM books_clean
    WHERE num_pages IS NOT NULL
)
SELECT
    page_quartile,
    MIN(num_pages)               AS min_pages,
    MAX(num_pages)               AS max_pages,
    COUNT(*)                     AS books,
    ROUND(AVG(average_rating), 3) AS avg_rating
FROM ranked
GROUP BY page_quartile
ORDER BY page_quartile;


-- name: q2_most_consistent_authors
-- Q2: Who is the most consistent author?
-- Definition: at least 5 books in the dataset, ranked by their LOWEST-rated book
-- (a consistent author has no weak books), then by average rating.
WITH author_stats AS (
    SELECT
        author,
        COUNT(*)                      AS books,
        ROUND(AVG(average_rating), 2) AS avg_rating,
        MIN(average_rating)           AS worst_book_rating,
        MAX(average_rating)           AS best_book_rating,
        -- SQLite has no STDEV(), so: sqrt(mean of squares - square of mean)
        ROUND(SQRT(MAX(0, AVG(average_rating * average_rating)
                          - AVG(average_rating) * AVG(average_rating))), 3) AS rating_std
    FROM books_clean
    GROUP BY author
    HAVING COUNT(*) >= 5
)
SELECT
    RANK() OVER (ORDER BY worst_book_rating DESC, avg_rating DESC) AS rank,
    author, books, avg_rating, worst_book_rating, best_book_rating, rating_std
FROM author_stats
ORDER BY rank
LIMIT 10;


-- name: q3_rating_by_decade
-- Q3: How does the average rating change by publication decade?
-- Only decades from 1900 with at least 20 books, so small groups don't mislead.
SELECT
    (pub_year / 10) * 10          AS decade,
    COUNT(*)                      AS books,
    ROUND(AVG(average_rating), 3) AS avg_rating
FROM books_clean
WHERE pub_year >= 1900
GROUP BY decade
HAVING COUNT(*) >= 20
ORDER BY decade;


-- name: q4_top_genres
-- Q4: What are the most popular genres?
-- Raw tags are noisy ("to-read", "owned", "kindle") and have synonyms ("ya" = "young-adult"),
-- so we map tags to a fixed genre list, then give each book ONE main genre:
-- the genre tag users applied to it most often (ROW_NUMBER picks the top one).
WITH genre_map(tag_name, genre) AS (
    VALUES
        ('fantasy', 'Fantasy'),
        ('young-adult', 'Young Adult'), ('ya', 'Young Adult'),
        ('romance', 'Romance'), ('chick-lit', 'Romance'),
        ('mystery', 'Mystery & Crime'), ('crime', 'Mystery & Crime'),
        ('thriller', 'Thriller'),
        ('science-fiction', 'Science Fiction'), ('sci-fi', 'Science Fiction'),
        ('dystopia', 'Science Fiction'), ('dystopian', 'Science Fiction'),
        ('historical-fiction', 'Historical Fiction'),
        ('non-fiction', 'Non-fiction'), ('nonfiction', 'Non-fiction'),
        ('history', 'Non-fiction'), ('biography', 'Non-fiction'), ('memoir', 'Non-fiction'),
        ('self-help', 'Non-fiction'), ('psychology', 'Non-fiction'),
        ('business', 'Non-fiction'), ('philosophy', 'Non-fiction'),
        ('horror', 'Horror'),
        ('classics', 'Classics'), ('classic', 'Classics'),
        ('childrens', 'Children''s'), ('children', 'Children''s'),
        ('graphic-novels', 'Comics & Manga'), ('comics', 'Comics & Manga'), ('manga', 'Comics & Manga'),
        ('contemporary', 'Contemporary'),
        ('paranormal', 'Paranormal'),
        ('poetry', 'Poetry'),
        ('humor', 'Humor')
),
book_genre_votes AS (
    -- How many times users tagged each book with each genre
    SELECT bt.goodreads_book_id, gm.genre, SUM(bt.count) AS votes
    FROM book_tags AS bt
    JOIN tags      AS t  ON t.tag_id = bt.tag_id
    JOIN genre_map AS gm ON gm.tag_name = t.tag_name
    GROUP BY bt.goodreads_book_id, gm.genre
),
main_genre AS (
    SELECT goodreads_book_id, genre
    FROM (
        SELECT
            goodreads_book_id,
            genre,
            ROW_NUMBER() OVER (PARTITION BY goodreads_book_id ORDER BY votes DESC) AS rn
        FROM book_genre_votes
    )
    WHERE rn = 1
)
SELECT
    mg.genre,
    COUNT(*)                                            AS books,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_books,
    ROUND(AVG(bc.average_rating), 3)                    AS avg_rating,
    SUM(bc.ratings_count)                               AS total_ratings
FROM main_genre AS mg
JOIN books_clean AS bc ON bc.goodreads_book_id = mg.goodreads_book_id
GROUP BY mg.genre
ORDER BY books DESC;


-- name: q5_series_vs_standalone
-- Q5: Are series books liked more than standalone books?
SELECT
    CASE is_series WHEN 1 THEN 'Series' ELSE 'Standalone' END AS book_type,
    COUNT(*)                         AS books,
    ROUND(AVG(average_rating), 3)    AS avg_rating,
    ROUND(AVG(ratings_count))        AS avg_ratings_count
FROM books_clean
GROUP BY is_series;


-- name: q5b_rating_by_series_position
-- Follow-up to Q5: do later books in a series get higher ratings than book #1?
-- (If yes, a likely reason: only fans who liked book #1 keep reading and rating.)
SELECT
    CASE WHEN series_number >= 5 THEN '5+' ELSE CAST(series_number AS TEXT) END AS series_position,
    COUNT(*)                         AS books,
    ROUND(AVG(average_rating), 3)    AS avg_rating,
    ROUND(AVG(ratings_count))        AS avg_ratings_count
FROM books_clean
WHERE is_series = 1 AND series_number >= 1
GROUP BY series_position
ORDER BY MIN(series_number);
