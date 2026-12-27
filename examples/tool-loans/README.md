# Tool loans

Example service: tracks who has borrowed which shop tool. Standard library only.

- `LOANS_DB=loans.db LOANS_TOKEN=... python3 server.py` serves the JSON API on port 8099.
- `GET /tools?sort=name&page=1` lists tools, 50 to a page.
- `POST /tools`, `POST /tools/<id>`, `POST /loans`, `POST /loans/<id>/return` and
  `POST /loans/<id>/transfer` change data and need the `X-Loan-Token` header.
- `due` on a loan is an ISO 8601 date and time, for example `2027-01-15T18:00:00Z`.
- Setting `quantity` to 0 retires a tool without deleting its history.
- `backup.sh` runs nightly from cron and keeps the newest seven copies.
