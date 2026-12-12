-- NEFT batch life cycle: build -> settle -> (optionally) return single credits.
--
-- NEFT settles in half-hourly windows; here a day has 48 windows and window N
-- closes at settlement_date + N * 30 minutes. A batch for window N picks up
-- every PENDING transaction received before that cut-off (including any left
-- over from earlier windows).
--
-- The procedures do not COMMIT: the caller owns the transaction. Audit rows
-- are written autonomously by neft_audit_pkg and survive a caller's rollback.
CREATE OR REPLACE PACKAGE neft_batch_pkg AUTHID DEFINER AS

    -- Window number (1..48) that a timestamp falls into.
    FUNCTION window_for (p_ts IN TIMESTAMP) RETURN PLS_INTEGER;

    -- Cut-off timestamp of a window: transactions received before it belong in.
    FUNCTION window_cutoff (
        p_settlement_date IN DATE,
        p_window_no       IN PLS_INTEGER
    ) RETURN TIMESTAMP;

    -- Groups pending transactions into a new batch and returns its id.
    -- Raises e_invalid_window, e_batch_exists or e_no_pending.
    FUNCTION build_batch (
        p_settlement_date IN DATE,
        p_window_no       IN PLS_INTEGER
    ) RETURN neft_batch.batch_id%TYPE;

    -- Marks a BUILT batch and all its credits SETTLED.
    -- Raises e_batch_not_found or e_invalid_state.
    PROCEDURE settle_batch (p_batch_id IN neft_batch.batch_id%TYPE);

    -- Returns one settled credit to the remitter with a reason code.
    -- Raises e_txn_not_found, e_bad_reason or e_invalid_state.
    PROCEDURE return_txn (
        p_utr         IN neft_txn.utr%TYPE,
        p_reason_code IN neft_txn.return_reason%TYPE
    );

END neft_batch_pkg;
/
