-- Shared, named exceptions for the NEFT batch engine.
-- Every error the engine raises on purpose has a fixed code in the
-- -20100..-20199 range, so callers (and tests) can catch it by name.
CREATE OR REPLACE PACKAGE neft_errors_pkg AUTHID DEFINER AS

    c_batch_not_found  CONSTANT PLS_INTEGER := -20101;
    c_invalid_state    CONSTANT PLS_INTEGER := -20102;
    c_no_pending       CONSTANT PLS_INTEGER := -20103;
    c_txn_not_found    CONSTANT PLS_INTEGER := -20104;
    c_bad_reason       CONSTANT PLS_INTEGER := -20105;
    c_invalid_window   CONSTANT PLS_INTEGER := -20106;
    c_batch_exists     CONSTANT PLS_INTEGER := -20107;

    e_batch_not_found  EXCEPTION;
    e_invalid_state    EXCEPTION;
    e_no_pending       EXCEPTION;
    e_txn_not_found    EXCEPTION;
    e_bad_reason       EXCEPTION;
    e_invalid_window   EXCEPTION;
    e_batch_exists     EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_batch_not_found, -20101);
    PRAGMA EXCEPTION_INIT(e_invalid_state,   -20102);
    PRAGMA EXCEPTION_INIT(e_no_pending,      -20103);
    PRAGMA EXCEPTION_INIT(e_txn_not_found,   -20104);
    PRAGMA EXCEPTION_INIT(e_bad_reason,      -20105);
    PRAGMA EXCEPTION_INIT(e_invalid_window,  -20106);
    PRAGMA EXCEPTION_INIT(e_batch_exists,    -20107);

END neft_errors_pkg;
/
