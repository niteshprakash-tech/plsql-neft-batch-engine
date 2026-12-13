-- Helpers shared by the utPLSQL suites (not a suite itself).
-- Inserts synthetic credits only: dummy IFSCs and account numbers.
CREATE OR REPLACE PACKAGE test_neft_data AUTHID DEFINER AS

    -- Settlement day used by every suite. Older than the demo data, so a
    -- credit the demo leaves PENDING can never fall into a test window.
    c_day CONSTANT DATE := DATE '2025-03-03';

    -- Adds one PENDING credit received on c_day at p_hhmi ('HH24:MI').
    PROCEDURE add_txn (
        p_utr    IN VARCHAR2,
        p_amount IN NUMBER,
        p_hhmi   IN VARCHAR2
    );

    -- Adds two credits in window 21 (10:00-10:30) and one in window 22,
    -- builds window 21 and returns the new batch id.
    FUNCTION built_batch RETURN neft_batch.batch_id%TYPE;

    -- Same as built_batch, then settles it.
    FUNCTION settled_batch RETURN neft_batch.batch_id%TYPE;

    FUNCTION txn_status (p_utr IN VARCHAR2) RETURN neft_txn.status%TYPE;

    FUNCTION audit_count (
        p_entity_type IN VARCHAR2,
        p_entity_id   IN NUMBER,
        p_action      IN VARCHAR2
    ) RETURN PLS_INTEGER;

    FUNCTION txn_id (p_utr IN VARCHAR2) RETURN neft_txn.txn_id%TYPE;

END test_neft_data;
/
