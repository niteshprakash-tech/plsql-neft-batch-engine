# plsql-neft-batch-engine

> **Work in progress** – being built step by step; see [docs/ROADMAP.md](docs/ROADMAP.md).

Oracle PL/SQL packages that model the life of an NEFT batch: pending payment
instructions are grouped into a batch for a settlement window, the batch is
settled, and individual credits can be returned with a reason code. Every state
change is written to an audit log through an autonomous transaction, so the
trail survives even when the business transaction rolls back.

Planned pieces:

- schema: transactions, batches, batch items, audit log
- `neft_audit_pkg` – autonomous-transaction audit logger
- `neft_batch_pkg` – build, settle and return, with named exceptions
- triggers that guard status transitions
- utPLSQL tests run in GitHub Actions against the `gvenzl/oracle-free` container

All data is synthetic. This is a learning/portfolio project, not the real NEFT
system or any bank's implementation.

## License

MIT – see [LICENSE](LICENSE).
