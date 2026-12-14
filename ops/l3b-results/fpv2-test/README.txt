fingerprint.sql v2 test (verifier A45e), 14 Dec. Synthetic local PG17.12 only; no production data.
Schema: backend c95625173edd migrations 1-77 + prisma/sql/ledger-triggers.sql + real Prisma _prisma_migrations table + pg_trgm.
Databases: fp_glibc (LC_COLLATE en_US.utf8, glibc) and fp_c (C). TimeZones: UTC and Asia/Bahrain (PGTZ).
v1 reproduces both L3b FAILs: columns c92e7269 (UTC) / 6a2ae5ca (Bahrain); triggers e4fcba47 (en_US) / c4e8234e (C).
v1 schema_functions is also collation-sensitive (differs fp_glibc vs fp_c).
v2: all four outputs byte-identical (sha256 324c1bfd...), and equal to v1 under C+UTC.
Not exercised: trial_balance_hash and table-list ordering with rows (tables empty here).
