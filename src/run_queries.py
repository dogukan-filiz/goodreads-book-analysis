"""Run every query in sql/analysis_queries.sql against data/books.db and print the results.

Run from the project root, after src/load_to_sqlite.py:
    python src/run_queries.py

The notebook also imports load_queries() from here, so the SQL lives in one place.
"""

import sqlite3
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "data" / "books.db"
SQL_PATH = ROOT / "sql" / "analysis_queries.sql"


def load_queries(path: Path = SQL_PATH) -> dict[str, str]:
    """Split the .sql file into {query_name: sql_text} using the '-- name:' markers."""
    queries: dict[str, str] = {}
    current_name = None
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("-- name:"):
            current_name = line.removeprefix("-- name:").strip()
            queries[current_name] = ""
        elif current_name is not None:
            queries[current_name] += line + "\n"
    return queries


def main() -> None:
    pd.set_option("display.width", 200)
    queries = load_queries()

    with sqlite3.connect(DB_PATH) as conn:
        for name, sql in queries.items():
            if name.startswith("create_"):
                conn.executescript(sql)  # setup step (views), returns no rows
                print(f"[ok] {name}\n")
            else:
                print(f"=== {name} ===")
                print(pd.read_sql_query(sql, conn).to_string(index=False), "\n")


if __name__ == "__main__":
    main()
