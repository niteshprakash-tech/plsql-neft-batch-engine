-- Installs the NEFT batch engine into the current schema.
-- Usage (SQL*Plus / SQLcl):  @src/install.sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET ECHO OFF FEEDBACK ON

PROMPT == Schema
@@schema/01_tables.sql
@@schema/02_reference_data.sql

PROMPT == Install complete
