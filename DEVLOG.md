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
