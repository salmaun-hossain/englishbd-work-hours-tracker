# Security report

The local database uses app-private storage, foreign keys and transactions. Android automatic backup is disabled. Restore validates file size, digest, file format, table shape, rates, timestamps, references, duplicates, and break overlap. Protected backups also authenticate the payload with AES-GCM. CSV protects user-controlled text against formula injection. The export share provider grants access to a generated file for the selected Android share destination. Verification tokens and signed entitlement grants use protected storage. Upload signing material and build caches are excluded from Git.

OSV querybatch scanned 104 locked hosted Dart packages with zero returned matches. npm reported zero advisories during install for the 23 installed verifier dependencies. These scans cover published advisory databases; Android Maven dependencies and native binary alignment require separate artifact inspection. Independent security review remains pending.
