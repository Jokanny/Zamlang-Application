"""Create the database (if it doesn't exist) and all tables.

    python scripts/init_db.py

Safe to run again: existing databases and tables are left as they are.
"""

from __future__ import annotations

import sys
from pathlib import Path

from sqlalchemy import create_engine, text
from sqlalchemy.engine import make_url

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app import create_app, db  # noqa: E402
from app.config import Config  # noqa: E402


def ensure_mysql_database(url_string: str) -> None:
    url = make_url(url_string)
    if not url.drivername.startswith("mysql") or not url.database:
        return
    # Connect to the server without selecting a database ("" clears it; None would keep it).
    server = create_engine(url.set(database=""))
    with server.connect() as conn:
        conn.execute(text(
            f"CREATE DATABASE IF NOT EXISTS `{url.database}` "
            "CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
        ))
    server.dispose()
    print(f"Database `{url.database}` is ready.")


def main() -> None:
    ensure_mysql_database(Config.SQLALCHEMY_DATABASE_URI)
    app = create_app()
    with app.app_context():
        db.create_all()
        print("Tables:", ", ".join(sorted(db.metadata.tables)))


if __name__ == "__main__":
    main()
