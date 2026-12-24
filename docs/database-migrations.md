# Database migration policy

## Current state

The API currently calls SQLAlchemy `Base.metadata.create_all()` during startup. The live schema is therefore not yet governed by versioned migrations. Alembic configuration and the SQLAlchemy metadata integration are present, but **there is intentionally no baseline revision and no migration has been run**.

The initial schema includes accounts, research history, authentication rate-limit counters, sessions and watchlists. The ORM definitions currently live in `backend/app/accounts.py`.

## Safety rules

1. Never point a migration command at production until the owner has approved a separately reviewed migration and recovery plan.
2. Do not run `alembic upgrade`, `stamp`, or an autogenerate command against production as part of routine engineering work.
3. Do not infer that an empty Alembic revision history means the database is empty. Existing deployments may already contain tables created by `create_all()`.
4. Before the first revision, inspect and document the actual deployed schema, compare it with `Base.metadata`, and reconcile drift. Include indexes, constraints, server defaults, data types and ownership—not only table names.
5. Create and test an initial baseline against a disposable database. For an existing database, use `alembic stamp` only after an explicit schema-parity check and owner-approved runbook. For a new database, the baseline revision must create the complete supported schema.
6. Test upgrade from an empty database, baseline adoption for a copy of the existing schema, forward repair, and restore before switching application startup away from `create_all()`.
7. Keep schema changes additive and backward-compatible where practical. Destructive changes require a separate reviewed migration and recovery plan.

## Local tooling

Install backend dependencies:

```bash
pip install -r backend/requirements-dev.txt
```

Inspect the configured migration history (currently empty):

```bash
alembic -c backend/alembic.ini history
```

Offline SQL generation is supported without a database connection once revisions exist:

```bash
alembic -c backend/alembic.ini upgrade head --sql
```

Online commands require an explicit `DATABASE_URL`; the environment refuses to select a local or default database implicitly. Use a disposable local database for migration development. Never paste connection strings or credentials into logs, issues or pull requests.

## Follow-up gates

- Owner-approved read-only inspection of the deployed schema.
- Reconciliation report comparing deployed schema and ORM metadata.
- Reviewed initial baseline revision and disposable-database tests.
- Backup and restore rehearsal, plus a documented recovery procedure.
- A separate approved change to replace startup `create_all()` with migration-managed startup after the gates above pass.
