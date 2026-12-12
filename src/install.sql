-- Installs the NEFT batch engine into the current schema.
-- Usage (SQL*Plus / SQLcl):  @src/install.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET ECHO OFF FEEDBACK ON

PROMPT == Schema
@@schema/01_tables.sql
@@schema/02_reference_data.sql

PROMPT == Packages
@@packages/neft_errors_pkg.pks
@@packages/neft_audit_pkg.pks
@@packages/neft_audit_pkg.pkb
@@packages/neft_batch_pkg.pks
@@packages/neft_batch_pkg.pkb

PROMPT == Triggers
@@triggers/neft_txn_status_trg.sql
@@triggers/neft_batch_status_trg.sql

PROMPT == Install complete
