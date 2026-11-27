# Security report

Local DB uses app-private storage, foreign keys and transactions. Android app backup is disabled. Restore validates file size, digest, format version, table shape, rates, timestamps, references, duplicates, and break overlap. CSV sanitizes user-controlled formula prefixes. Release credentials and stores are excluded from Git. Independent security review, dependency audit and device checks are pending.
