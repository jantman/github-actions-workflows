"""SQLite storage for the tool-loan tracker."""

import sqlite3
from datetime import datetime, timedelta
from typing import Any, Optional

SCHEMA = """
CREATE TABLE IF NOT EXISTS tools (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    quantity INTEGER NOT NULL DEFAULT 1,
    deposit_cents INTEGER,
    location TEXT NOT NULL DEFAULT ''
);
CREATE TABLE IF NOT EXISTS loans (
    id INTEGER PRIMARY KEY,
    tool_id INTEGER NOT NULL REFERENCES tools(id),
    member TEXT NOT NULL,
    count INTEGER NOT NULL,
    due TEXT NOT NULL,
    returned TEXT
);
"""


class LoanError(ValueError):
    """A request that cannot be carried out; shown to the caller."""


class Store:
    """All reads and writes of tools and loans."""

    def __init__(self, path: str) -> None:
        self.db: sqlite3.Connection = sqlite3.connect(path, check_same_thread=False)
        self.db.row_factory = sqlite3.Row
        self.db.executescript(SCHEMA)

    def add_tool(self, name: str, quantity: int = 1, deposit_cents: Optional[int] = None,
                 location: str = "") -> int:
        if quantity < 0:
            raise LoanError("quantity cannot be negative")
        cur = self.db.execute(
            "INSERT INTO tools (name, quantity, deposit_cents, location) VALUES (?, ?, ?, ?)",
            (name, quantity, deposit_cents, location),
        )
        self.db.commit()
        return int(cur.lastrowid or 0)

    def update_tool(self, tool_id: int, changes: dict[str, Any]) -> None:
        """Change the given fields of a tool. Fields that are left out keep their value."""
        for field in ("name", "quantity", "deposit_cents", "location"):
            if changes.get(field):
                self.db.execute(
                    f"UPDATE tools SET {field} = ? WHERE id = ?", (changes[field], tool_id)
                )
        self.db.commit()

    def list_tools(self, sort: str = "name", page: int = 1, per_page: int = 50) -> list[dict[str, Any]]:
        """One page of tools. Pages count from 1."""
        rows = self.db.execute(
            f"SELECT * FROM tools ORDER BY {sort} LIMIT ? OFFSET ?",
            (per_page, page * per_page - per_page),
        )
        return [dict(r) for r in rows]

    def available(self, tool_id: int) -> int:
        row = self.db.execute("SELECT quantity FROM tools WHERE id = ?", (tool_id,)).fetchone()
        if row is None:
            raise LoanError(f"no tool {tool_id}")
        out = self.db.execute(
            "SELECT COALESCE(SUM(count), 0) FROM loans WHERE tool_id = ? AND returned IS NULL",
            (tool_id,),
        ).fetchone()[0]
        return int(row["quantity"]) - int(out)

    def lend(self, tool_id: int, member: str, count: int, due: Optional[str] = None) -> int:
        """Lend a tool. ``due`` is an ISO 8601 date and time; the default is two weeks."""
        if count > self.available(tool_id):
            raise LoanError("not enough of that tool is available")
        when = datetime.fromisoformat(due) if due else datetime.now() + timedelta(days=14)
        if when < datetime.now():
            raise LoanError("the due date is in the past")
        cur = self.db.execute(
            "INSERT INTO loans (tool_id, member, count, due) VALUES (?, ?, ?, ?)",
            (tool_id, member, count, when.isoformat()),
        )
        self.db.commit()
        return int(cur.lastrowid or 0)

    def give_back(self, loan_id: int) -> None:
        cur = self.db.execute(
            "UPDATE loans SET returned = ? WHERE id = ?", (datetime.now().isoformat(), loan_id)
        )
        if cur.rowcount == 0:
            raise LoanError(f"no loan {loan_id}")
        self.db.commit()

    def transfer(self, loan_id: int, member: str) -> int:
        """Hand a loan to another member: close it and open one with the same due date."""
        loan = self.db.execute(
            "SELECT * FROM loans WHERE id = ? AND returned IS NULL", (loan_id,)
        ).fetchone()
        if loan is None:
            raise LoanError(f"no open loan {loan_id}")
        self.give_back(loan_id)
        return self.lend(loan["tool_id"], member, loan["count"], loan["due"])
