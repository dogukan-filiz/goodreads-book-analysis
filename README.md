# What Makes a Book Well-Liked? — Goodreads Data Analysis

An end-to-end analysis of the **10,000 most popular books on Goodreads**, using **SQL (SQLite)** for the analysis and **Python (pandas, matplotlib)** for validation and charts.

**Workflow:** download raw CSV → load into SQLite → answer questions with SQL → check and visualise in a Jupyter notebook.

## Questions

1. Do longer books get higher ratings?
2. Who is the most consistent author?
3. How does the average rating change by publication decade?
4. What are the most popular genres?
5. Are series books liked more than standalone books? (+ follow-up: does the rating change along a series?)

## Key Findings

| # | Question | Answer |
|---|----------|--------|
| 1 | Longer books rated higher? | **No.** Very weak link (Spearman r = 0.06); the pattern is U-shaped, not linear |
| 2 | Most consistent author? | **Bill Watterson** (*Calvin and Hobbes*): 13 books, his weakest still rates 4.61 |
| 3 | Rating by decade? | **Flat**, about 4.0 in every decade since 1900 |
| 4 | Most popular genres? | **Non-fiction** has the most books; **Fantasy** has the most ratings (80M) |
| 5 | Series vs standalone? | **Series rate higher** (4.06 vs 3.95), and later volumes rate higher still |

### 1. Longer books are not clearly rated higher

![Average rating by page count](images/q1_pages_vs_rating.png)

Pearson correlation was 0.13, but Spearman was only 0.06. The gap came from outliers: box sets such as *Harry Potter Boxset* (4,100 pages, 4.74) and *A Song of Ice and Fire #1-5* (5,216 pages, 4.63). Without books over 1,000 pages, Pearson drops to 0.05. Short books (mostly comics and children's books) are the second-highest group.

### 2. The most consistent authors

![Most consistent authors](images/q2_consistent_authors.png)

**Consistent** means at least 5 books, ranked by the rating of the author's **weakest** book. A high average can hide weak books, but a high minimum can't.

### 3. Ratings stay flat across a century

![Average rating by decade](images/q3_rating_by_decade.png)

Most books in the dataset were published after 2000. Older books in a "top 10k" list are survivors: only the classics still read today made it in (**survivorship bias**). So "old books are as good as new ones" is not a safe conclusion.

### 4. Most popular genres

![Top genres](images/q4_top_genres.png)

User tags are noisy (`to-read`, `owned`, `kindle`) and have synonyms (`ya` = `young-adult`), so I mapped them to 16 genres. Each book gets one **main genre**: the genre users tagged it with most often. Smaller, fan-driven genres (Comics & Manga, Paranormal, Poetry) have the highest average ratings.

### 5. Series books are rated higher, and ratings climb along a series

![Series vs standalone](images/q5_series_vs_standalone.png)

Book #1 averages 4.00, while books #5 and later average 4.12, and the number of ratings halves along the way. The likely reason is **selection bias**: readers who didn't like book #1 stop reading, so later books are rated mostly by fans.

## SQL Highlights

All queries are in [`sql/analysis_queries.sql`](sql/analysis_queries.sql). Techniques used:

- **CTEs** and a cleaned **view** (`books_clean`) that every query builds on
- **Window functions:** `NTILE` (page-length quarters), `RANK` (author ranking), `ROW_NUMBER` (main genre per book), `SUM() OVER ()` (percent of total)
- **Data cleaning in SQL:** string functions to extract the main author and series number, `CASE`, `NULLIF`
- A `VALUES` lookup table to map noisy tags to genres
- Standard deviation computed manually, because SQLite has no `STDEV()`

Example: picking one main genre per book with `ROW_NUMBER()`:

```sql
SELECT goodreads_book_id, genre
FROM (
    SELECT
        goodreads_book_id,
        genre,
        ROW_NUMBER() OVER (PARTITION BY goodreads_book_id ORDER BY votes DESC) AS rn
    FROM book_genre_votes
)
WHERE rn = 1
```

## Project Structure

```
├── src/
│   ├── download_data.py     # downloads the dataset and extracts page counts from raw XML
│   ├── load_to_sqlite.py    # loads the CSV files into data/books.db
│   └── run_queries.py       # runs every query in the .sql file and prints the results
├── sql/
│   └── analysis_queries.sql # all SQL: cleaned view + one query per question
├── notebooks/
│   └── analysis.ipynb       # analysis, charts and written findings
├── images/                  # charts used in this README
├── DEVLOG.md                # step-by-step log of decisions and findings
└── requirements.txt
```

## How to Run

Requires Python 3.10+.

```bash
git clone https://github.com/dogukan-filiz/goodreads-book-analysis.git
cd goodreads-book-analysis
python -m venv .venv

# Windows
.venv\Scripts\activate
# macOS / Linux
source .venv/bin/activate

pip install -r requirements.txt

python src/download_data.py    # about 75 MB download, takes a minute
python src/load_to_sqlite.py   # creates data/books.db
python src/run_queries.py      # prints the SQL results
jupyter notebook notebooks/analysis.ipynb
```

The raw data and database are not committed. The scripts recreate them.

## Data Source

**goodbooks-10k** by Zygmunt Zając: <https://github.com/zygmuntz/goodbooks-10k>

The data comes from Goodreads and is licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). This project uses `books.csv`, `tags.csv`, `book_tags.csv` and the page count field from `books_xml.zip`. `ratings.csv` was not needed, because `books.csv` already contains average ratings and rating counts.

## Limitations

- Goodreads users are not all readers: ratings come from people who chose to read *and* rate a book.
- The dataset only covers the 10,000 most popular books.
- All findings are correlations, not causes.
- Genres and series are inferred from user tags and title patterns, so some books are misclassified.
- About 9% of books have no page count and are excluded from Question 1.

## About This Project

Built with AI pair-programming assistance. The questions, analysis decisions and interpretation are my own. See [`DEVLOG.md`](DEVLOG.md) for the reasoning behind each step.
