# plsql-neft-batch-engine

[![ci](https://github.com/niteshprakash-tech/plsql-neft-batch-engine/actions/workflows/ci.yml/badge.svg)](https://github.com/niteshprakash-tech/plsql-neft-batch-engine/actions/workflows/ci.yml)

Oracle PL/SQL packages that model the life of an NEFT batch. Pending credit
instructions are grouped into a batch for a half-hourly settlement window, the
batch is settled, and individual credits can be returned with an ISO 20022-style
reason code. Every state change is written to an audit log through an
**autonomous transaction**, so the trail survives even when the business
transaction rolls back. Row-level triggers guard the status life cycle against
direct `UPDATE`s, every deliberate error is a **named exception** with a fixed
code, and 23 **utPLSQL** tests run in GitHub Actions against the
`gvenzl/oracle-free` container.

All data is synthetic. This is a learning/portfolio project, not the real NEFT
system or any bank's implementation.

## Quick start

You need an Oracle database (19c or later; CI uses Oracle Database Free 23ai)
and a schema with `CREATE TABLE/PACKAGE/TRIGGER` privileges.

```bash
# a throw-away database, same image as CI
docker run -d --name neft-db -p 1521:1521 \
  -e ORACLE_PASSWORD=sys_pw -e APP_USER=neft -e APP_USER_PASSWORD=neft_pw \
  gvenzl/oracle-free:23-slim-faststart

cd src     && sqlplus neft/neft_pw@//localhost/FREEPDB1 @install.sql && cd ..
sqlplus -S neft/neft_pw@//localhost/FREEPDB1 @scripts/demo.sql
```

Using the packages from your own PL/SQL:

```sql
DECLARE
    l_batch_id NUMBER;
BEGIN
    l_batch_id := neft_batch_pkg.build_batch(DATE '2026-01-05', 21); -- window 21 = cut-off 10:30
    neft_batch_pkg.settle_batch(l_batch_id);
    neft_batch_pkg.return_txn('DEMO00000000000000004', 'AC04');
    COMMIT;  -- the packages never commit; the caller owns the transaction
EXCEPTION
    WHEN neft_errors_pkg.e_no_pending THEN NULL;  -- nothing to batch in that window
END;
/
```

`src/uninstall.sql` drops everything again.

## Sample output

`scripts/demo.sql`, copied from the CI run: seven credits, two windows, one
return, one refused double settlement, then a `ROLLBACK` that removes the
business data but not the audit rows.

```text
== Load 7 synthetic credits received on 2026-01-05
== Build and settle window 21 (cut-off 10:30)
== Build and settle window 22 (cut-off 11:00)
== Return one credit: AC04 (closed account)
== Try to settle window 21 again (must be refused)
  refused: ORA-20102: Batch 15 is SETTLED, expected BUILT

Batches
  window 21  SETTLED   4 credits  total   115,650.75
  window 22  SETTLED   2 credits  total     9,199.99

Credits
  DEMO00000000000000001  Asha Traders        12,500.00  SETTLED  w21
  DEMO00000000000000002  Blue River Foods     4,800.75  SETTLED  w21
  DEMO00000000000000003  Chandra Textiles    98,000.00  SETTLED  w21
  DEMO00000000000000004  Delta Hardware         350.00  RETURNED w21  reason AC04
  DEMO00000000000000005  Evergreen Clinic     7,200.00  SETTLED  w22
  DEMO00000000000000006  Fern Book House      1,999.99  SETTLED  w22
  DEMO00000000000000007  Gulmohar Stores     15,000.00  PENDING

Audit trail
  BATCH BUILD           - -> BUILT            4 items, total 115650.75
  BATCH SETTLE          BUILT -> SETTLED      4 credits settled
  BATCH BUILD           - -> BUILT            2 items, total 9199.99
  BATCH SETTLE          BUILT -> SETTLED      2 credits settled
  TXN   RETURN          SETTLED -> RETURNED   Reason AC04
  BATCH SETTLE_REJECTED SETTLED -> SETTLED    Batch is not in BUILT state

After ROLLBACK: 0 demo batches left
After ROLLBACK: 6 audit rows kept (autonomous transaction)
```

Note the first credit (09:52) was in an earlier window that was never built: it
is carried into window 21, and the 11:02 credit stays `PENDING` for a later
window.

## Design notes

- **Windows.** A day has 48 half-hourly windows; window *N* closes at
  `settlement_date + N * 30 min`. `build_batch` takes every `PENDING` credit
  received before the cut-off (`SELECT ... FOR UPDATE`, so two sessions cannot
  batch the same rows), bulk-inserts the items with `FORALL`, and stores the
  count and total on the batch. A unique key on `(settlement_date, window_no)`
  backs up the "already built" check against a race.
- **State machine.** Credit: `PENDING -> BATCHED -> SETTLED -> RETURNED`.
  Batch: `BUILT -> SETTLED`. The packages check the state first and raise a
  named exception; the triggers enforce the same rules for anyone who bypasses
  the packages with plain SQL, and stamp `updated_at` / `settled_at`.
- **Audit.** `neft_audit_pkg.log_event` is `PRAGMA AUTONOMOUS_TRANSACTION`:
  rejected attempts (`SETTLE_REJECTED`, `RETURN_REJECTED`,
  `TRANSITION_REJECTED`) are recorded even though the caller's work is
  rolled back - which is exactly when you want to know what was attempted.
- **Errors.** `neft_errors_pkg` maps codes `-20101..-20107` to exceptions
  (`e_batch_not_found`, `e_invalid_state`, `e_no_pending`, `e_txn_not_found`,
  `e_bad_reason`, `e_invalid_window`, `e_batch_exists`) with
  `PRAGMA EXCEPTION_INIT`, so callers catch by name, not by number.
- **Transactions.** No package procedure commits; the caller decides.

## Project layout

```text
src/
  install.sql, uninstall.sql      install / drop everything, in dependency order
  schema/01_tables.sql            neft_txn, neft_batch, neft_batch_item, neft_audit_log, neft_return_reason
  schema/02_reference_data.sql    return reason codes (AC01, AC04, AC06, BE01, AM05)
  packages/neft_errors_pkg.pks    named exceptions and their codes
  packages/neft_audit_pkg.pk[sb]  autonomous-transaction audit logger
  packages/neft_batch_pkg.pk[sb]  window_for, window_cutoff, build_batch, settle_batch, return_txn
  triggers/neft_txn_status_trg.sql    credit status guard + updated_at
  triggers/neft_batch_status_trg.sql  batch status guard + settled_at
tests/
  test_neft_data.pk[sb]           shared fixtures (synthetic credits, helper queries)
  test_neft_audit.pk[sb]          utPLSQL suite: audit logger
  test_neft_build.pk[sb]          utPLSQL suite: windows and build_batch
  test_neft_settle.pk[sb]         utPLSQL suite: settle_batch and the batch trigger
  test_neft_return.pk[sb]         utPLSQL suite: return_txn and the credit trigger
  install_tests.sql, run_tests.sql
scripts/
  check_install.sql               fails if any object is invalid or missing
  smoke_test.sql                  plain-PL/SQL end-to-end check (no framework)
  demo.sql                        the sample output above
.github/workflows/ci.yml          Oracle Free service container -> install -> utPLSQL -> demo
```

## Running the tests

The tests use [utPLSQL v3](https://github.com/utPLSQL/utPLSQL). Install it once
per database as SYSDBA (from the unzipped release's `source` folder):

```bash
sqlplus "sys/sys_pw@//localhost/FREEPDB1 as sysdba" @install_headless.sql
```

then, as the application schema:

```bash
cd tests
sqlplus -S neft/neft_pw@//localhost/FREEPDB1 @install_tests.sql
sqlplus -S neft/neft_pw@//localhost/FREEPDB1 @run_tests.sql
```

Each test runs inside a savepoint that utPLSQL rolls back afterwards, so tests
leave no business data behind (audit rows stay, by design). CI does exactly
this on every push and fails unless the summary reads `0 failed, 0 errored`.
Output from the CI run:

```text
neft_audit_pkg: autonomous audit logger
writes one row with the given entity, action and statuses [.04 sec]
row survives a rollback of the calling transaction [.003 sec]
long messages are cut to 400 characters instead of failing [.004 sec]
neft_batch_pkg.build_batch: windows and batch building
window_for maps times to half-hourly windows 1..48 [.002 sec]
window_cutoff is settlement date + N * 30 minutes [.003 sec]
window outside 1..48 raises e_invalid_window [.002 sec]
empty window raises e_no_pending [.002 sec]
picks only credits received before the cut-off, with count and total [.006 sec]
credits left over from earlier windows are carried into the batch [.003 sec]
item_seq follows arrival order [.005 sec]
building the same window twice raises e_batch_exists [.003 sec]
writes a BUILD audit row [.003 sec]
neft_batch_pkg.return_txn and the transaction status trigger
returns a settled credit with its reason code and audits it [.005 sec]
unknown reason code raises e_bad_reason [.003 sec]
returning a credit that is not SETTLED raises e_invalid_state [.003 sec]
unknown UTR raises e_txn_not_found [.002 sec]
trigger blocks SETTLED -> PENDING and the rejection is audited [.004 sec]
trigger stamps updated_at; a caller cannot back-date it [.006 sec]
neft_batch_pkg.settle_batch
settles the batch and every credit in it, stamps settled_at [.004 sec]
leaves credits outside the batch untouched [.003 sec]
settling twice raises e_invalid_state and audits the rejection [.003 sec]
unknown batch raises e_batch_not_found [.002 sec]
trigger blocks a direct SETTLED -> BUILT update on the batch [.004 sec]
Finished in .129285 seconds
23 tests, 0 failed, 0 errored, 0 disabled, 0 warning(s)
```

## Why I built it

At Punjab National Bank I worked on the RTGS/NEFT 24x7 rollout and in L2/L3
production support on Oracle, and before that wrote PL/SQL for BFSI
clients at Sopra Steria. This project rebuilds the core idea of NEFT batch
processing from scratch, on synthetic data, to show how I structure PL/SQL:
packages with clear contracts, named exceptions, an audit trail that survives
rollbacks, and automated tests in CI.

## License

MIT - see [LICENSE](LICENSE).
