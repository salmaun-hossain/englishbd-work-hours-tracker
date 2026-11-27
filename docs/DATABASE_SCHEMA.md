# Database schema

SQLite version 1 uses jobs, sessions, and breaks. IDs are integer primary keys. Sessions reference their original job and preserve job name, currency, hourly rate, daily and weekly thresholds, and multiplier. Timestamps are UTC milliseconds and each session stores a timezone identifier. Active shifts have a null end. Active breaks have a null end. Partial unique indexes constrain active shifts and active breaks. Deleting a completed session cascades to its breaks. Foreign keys are enabled on open.

A checksummed version 1 JSON backup contains table data. The 8 MB import limit applies before parsing. Restore validates relationships, bounds, break overlap and duplicate records before replacing records transactionally. The UI asks the user to save a recovery copy first.
