"""Download the goodbooks-10k dataset into data/.

Source: https://github.com/zygmuntz/goodbooks-10k (CC BY-SA 4.0)

Files we download:
- books.csv       : one row per book (title, authors, year, average rating...)
- tags.csv        : tag id -> tag name
- book_tags.csv   : which tags users gave to which book, and how many times
- books_xml.zip   : raw Goodreads XML per book; we only read the page count
                    from it, because books.csv has no page column.

Run from the project root:
    python src/download_data.py
"""

import csv
import urllib.request
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

BASE_URL = "https://raw.githubusercontent.com/zygmuntz/goodbooks-10k/master/"
CSV_FILES = ["books.csv", "tags.csv", "book_tags.csv"]
XML_ZIP = "books_xml/books_xml.zip"

DATA_DIR = Path(__file__).resolve().parent.parent / "data"


def download(remote_path: str) -> Path:
    """Download one file into data/, skipping it if it is already there."""
    target = DATA_DIR / Path(remote_path).name
    if target.exists():
        print(f"Already exists, skipping: {target.name}")
    else:
        print(f"Downloading {remote_path} ...")
        urllib.request.urlretrieve(BASE_URL + remote_path, target)
    return target


def extract_page_counts(zip_path: Path, out_path: Path) -> None:
    """Read every XML file in the zip and save goodreads_book_id + num_pages."""
    rows = []
    with zipfile.ZipFile(zip_path) as archive:
        for name in archive.namelist():
            if not name.endswith(".xml"):
                continue
            try:
                root = ET.fromstring(archive.read(name))
            except ET.ParseError:
                continue  # skip broken files
            book_id = root.findtext("book/id")
            pages = (root.findtext("book/num_pages") or "").strip()
            if book_id:
                rows.append((int(book_id), int(pages) if pages.isdigit() else None))

    with open(out_path, "w", newline="", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow(["goodreads_book_id", "num_pages"])
        writer.writerows(rows)

    with_pages = sum(1 for _, p in rows if p)
    print(f"Saved {out_path.name}: {len(rows)} books, {with_pages} with a page count")


def main() -> None:
    DATA_DIR.mkdir(exist_ok=True)
    for name in CSV_FILES:
        download(name)

    pages_csv = DATA_DIR / "book_pages.csv"
    if pages_csv.exists():
        print(f"Already exists, skipping: {pages_csv.name}")
    else:
        zip_path = download(XML_ZIP)
        extract_page_counts(zip_path, pages_csv)
        zip_path.unlink()  # the zip is large and no longer needed

    print("Done. Files are in", DATA_DIR)


if __name__ == "__main__":
    main()
