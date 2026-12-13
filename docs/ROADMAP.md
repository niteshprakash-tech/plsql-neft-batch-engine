# Roadmap

Target completion: 2026-12-13

- [x] Schema: NEFT transactions, batches, batch items, audit log (identity keys), install script
- [x] Audit logger package (autonomous transaction) and shared exceptions package
- [x] Batch build: group pending transactions into a batch per settlement window
- [x] Settle batch and return individual credits with reason codes
- [x] Triggers: status-transition guard and audit timestamps
- [x] utPLSQL test packages for audit, build, settle and return
- [x] GitHub Actions CI: gvenzl/oracle-free container, install, run utPLSQL
- [x] Demo script, sample output and finished README

Status: complete
