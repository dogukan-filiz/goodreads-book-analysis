# Development Log

A short record of each step: what I did, why, and what I found.
Built with AI pair-programming assistance; analysis decisions and interpretation are my own.

---

## 2026-12-05 — Step 1: Environment check

**What:** Checked that Python 3.12, pip, Git and GitHub CLI are installed.

**Why:** Every later step depends on these tools; checking first avoids errors halfway through.

**Notes:** All tools were installed. The GitHub CLI login token had expired, so I logged in again with `gh auth login`.

---

## 2026-12-05 — Step 2: Project setup

**What:** Created a virtual environment (`.venv`), `requirements.txt` and `.gitignore`.

**Why:**
- A virtual environment keeps this project's libraries separate from other projects.
- `requirements.txt` pins exact versions (pandas, matplotlib, notebook) so anyone can rebuild the same environment with one command.
- `.gitignore` keeps the virtual environment and the data files out of Git: they are large and can always be recreated.

---

## 2026-12-05 — Step 3: Data download script

**What:** Wrote `src/download_data.py`, which downloads the goodbooks-10k dataset into `data/`.

**Why:** A script makes the project reproducible: nobody has to download files by hand, and the raw data does not need to live in the repository.

**Findings and decisions:**
- License is **CC BY-SA 4.0**: free to use with attribution. The source will be credited in the README.
- `books.csv` has **no page count column**, but Question 1 (do longer books get higher ratings?) needs it. The page count is only in a 56 MB archive of raw Goodreads XML files (`books_xml.zip`). The script downloads it, extracts just `num_pages`, saves it to `book_pages.csv`, then deletes the archive.
- Skipped `ratings.csv` (72 MB, 6M individual ratings): `books.csv` already has the average rating and rating counts, which is all our questions need.
- 9,101 of 10,000 books have a page count; 2 of those show 0 pages. Missing and zero values will be excluded from the page-length analysis.
- Running the script twice skips files that already exist.

---

## 2026-12-05 — Step 4: SQLite database and SQL analysis

**What:**
- `src/load_to_sqlite.py` loads the CSV files into a SQLite database (`data/books.db`) and adds indexes on the join columns.
- `sql/analysis_queries.sql` holds all SQL: a cleaned view (`books_clean`) and one query per question.
- `src/run_queries.py` runs every query and prints the result. The notebook will reuse it, so the SQL lives in one place.

**Why:** SQL is the main tool in most data analyst jobs. Answering the questions in SQL first, then visualising in Python, mirrors a real workflow: database → query → chart.

**SQL techniques used:** CTEs (`WITH`), window functions (`NTILE`, `RANK`, `ROW_NUMBER`, `SUM() OVER ()`), `CASE`, string functions for cleaning, `HAVING`, a `VALUES` lookup table, a view.

**Cleaning decisions:**
- Main author = first author listed (translators/illustrators are often listed second).
- Series books are detected from the title pattern `(Series Name, #N)`.
- 0 pages → missing. Negative tag counts (6 rows) dropped.
- Tags are noisy (`to-read`, `owned`, `kindle`) and have synonyms (`ya` / `young-adult`), so they are mapped to a fixed list of 16 genres. Each book gets one main genre: the one users tagged most.

**First findings:**
- **Q1 pages:** weak relationship. The longest quarter (427+ pages) rates highest (4.06), but the shortest quarter is second (4.02). Not a simple "longer = better".
- **Q2 consistency:** Bill Watterson (Calvin and Hobbes): 13 books, lowest-rated still 4.61.
- **Q3 decades:** ratings are flat, about 3.98–4.08 in every decade. Older books in a "top 10k" list are survivors (classics), which may push their averages up.
- **Q4 genres:** Non-fiction has the most books (16.6%), Fantasy has the most ratings in total (80M). Comics & Manga has the highest average (4.23).
- **Q5 series:** series books average 4.06 vs 3.95 for standalone. Added follow-up **Q5b**: later books in a series rate higher (#1: 4.00 → #5+: 4.12) while getting fewer ratings. Likely reason: only readers who liked book #1 continue (selection bias).

---

## 2026-12-05 — Step 5: Analysis notebook and charts

**What:** `notebooks/analysis.ipynb` runs the SQL queries (via `load_queries()` from `src/run_queries.py`), adds a correlation check in pandas, and draws 5 charts saved to `images/`. The notebook is committed with its outputs so it can be read directly on GitHub.

**Why:** SQL answers the questions; charts and short written findings make them easy to understand for someone who doesn't read SQL.

**Chart decisions:**
- Rating differences are small (3.9–4.2), so ratings are shown as dots/lines with a zoomed axis. Bars must start at 0, which would hide the differences.
- No dual y-axis: Q3 uses two stacked panels (rating on top, number of books below).
- One accent colour, light grid, values labelled directly on the chart.

**Correction found while charting (Q1):** Pearson r = 0.13 looked like a weak positive link, but Spearman r = 0.06. Checking the longest books showed why: box sets (A Song of Ice and Fire #1-5, Harry Potter Boxset) have thousands of pages and ratings above 4.6. Without books over 1,000 pages, Pearson drops to 0.05. Lesson: check outliers before trusting a correlation.

**Small issue:** pandas' Spearman needs scipy. Instead of adding a dependency, I computed it as Pearson correlation on ranks, which is the definition of Spearman.

---

## 2026-12-05 — Step 6: README

**What:** Wrote `README.md` in English: project summary, questions, findings table, one chart and short explanation per question, SQL highlights with an example query, project structure, how to run, data source and license, limitations.

**Why:** The README is the first (often the only) thing a recruiter reads. It leads with findings and charts, keeps the SQL skills visible, and explains how to reproduce everything.

**Notes:** The data source is credited as the CC BY-SA 4.0 license requires. The clone URL has a `<repo-name>` placeholder until the GitHub repository is created.
