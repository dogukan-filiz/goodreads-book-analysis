"""Load the downloaded CSV files into a SQLite database (data/books.db).

Run from the project root, after src/download_data.py:
    python src/load_to_sqlite.py
"""

import sqlite3
from pathlib import Path

import pandas as pd

DATA_DIR = Path(__file__).resolve().parent.parent / "data"
DB_PATH = DATA_DIR / "books.db"

# Only the columns we need; image URLs, ISBNs etc. are left out.
BOOK_COLUMNS = [
    "book_id", "goodreads_book_id", "authors", "original_publication_year",
    "title", "language_code", "average_rating", "ratings_count",
]


def main() -> None:
    books = pd.read_csv(DATA_DIR / "books.csv", usecols=BOOK_COLUMNS)
    pages = pd.read_csv(DATA_DIR / "book_pages.csv")
    tags = pd.read_csv(DATA_DIR / "tags.csv")
    book_tags = pd.read_csv(DATA_DIR / "book_tags.csv")

    # A few rows have a negative tag count, which is impossible: drop them.
    book_tags = book_tags[book_tags["count"] > 0]

    with sqlite3.connect(DB_PATH) as conn:
        for name, df in [("books", books), ("book_pages", pages),
                         ("tags", tags), ("book_tags", book_tags)]:
            df.to_sql(name, conn, if_exists="replace", index=False)
            print(f"{name}: {len(df):,} rows")

        # Indexes make the JOINs on these id columns fast.
        conn.execute("CREATE INDEX IF NOT EXISTS idx_book_tags_book ON book_tags(goodreads_book_id)")
        conn.execute("CREATE INDEX IF NOT EXISTS idx_book_tags_tag ON book_tags(tag_id)")
        conn.execute("CREATE INDEX IF NOT EXISTS idx_pages_book ON book_pages(goodreads_book_id)")

    print("Database saved to", DB_PATH)


if __name__ == "__main__":
    main()
