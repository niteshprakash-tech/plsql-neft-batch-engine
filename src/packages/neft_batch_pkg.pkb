CREATE OR REPLACE PACKAGE BODY neft_batch_pkg AS

    c_window_minutes CONSTANT PLS_INTEGER := 30;
    c_windows_a_day  CONSTANT PLS_INTEGER := 48;

    TYPE t_txn_ids IS TABLE OF neft_txn.txn_id%TYPE;
    TYPE t_amounts IS TABLE OF neft_txn.amount%TYPE;
    TYPE t_seqs    IS TABLE OF neft_batch_item.item_seq%TYPE;

    -- ------------------------------------------------------------------
    FUNCTION window_for (p_ts IN TIMESTAMP) RETURN PLS_INTEGER IS
    BEGIN
        RETURN TRUNC((EXTRACT(HOUR FROM p_ts) * 60 + EXTRACT(MINUTE FROM p_ts))
                     / c_window_minutes) + 1;
    END window_for;

    -- ------------------------------------------------------------------
    FUNCTION window_cutoff (
        p_settlement_date IN DATE,
        p_window_no       IN PLS_INTEGER
    ) RETURN TIMESTAMP IS
    BEGIN
        IF p_window_no IS NULL OR p_window_no NOT BETWEEN 1 AND c_windows_a_day THEN
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_invalid_window,
                'Window must be 1..' || c_windows_a_day || ', got ' || NVL(TO_CHAR(p_window_no), 'NULL'));
        END IF;
        RETURN CAST(TRUNC(p_settlement_date) AS TIMESTAMP)
             + NUMTODSINTERVAL(p_window_no * c_window_minutes, 'MINUTE');
    END window_cutoff;

    -- ------------------------------------------------------------------
    FUNCTION build_batch (
        p_settlement_date IN DATE,
        p_window_no       IN PLS_INTEGER
    ) RETURN neft_batch.batch_id%TYPE IS
        l_date     CONSTANT DATE := TRUNC(p_settlement_date);
        l_cutoff   TIMESTAMP;
        l_batch_id neft_batch.batch_id%TYPE;
        l_ids      t_txn_ids;
        l_amounts  t_amounts;
        l_seqs     t_seqs := t_seqs();
        l_count    PLS_INTEGER;
        l_total    NUMBER := 0;
        l_existing PLS_INTEGER;
    BEGIN
        l_cutoff := window_cutoff(l_date, p_window_no);

        SELECT COUNT(*) INTO l_existing
          FROM neft_batch
         WHERE settlement_date = l_date AND window_no = p_window_no;
        IF l_existing > 0 THEN
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_batch_exists,
                'Batch already built for ' || TO_CHAR(l_date, 'YYYY-MM-DD')
                || ' window ' || p_window_no);
        END IF;

        -- Lock the candidates so a concurrent build cannot take the same rows.
        SELECT txn_id, amount
          BULK COLLECT INTO l_ids, l_amounts
          FROM neft_txn
         WHERE status = 'PENDING'
           AND received_at < l_cutoff
         ORDER BY received_at, txn_id
           FOR UPDATE;

        IF l_ids.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_no_pending,
                'No pending transactions before ' || TO_CHAR(l_cutoff, 'YYYY-MM-DD HH24:MI'));
        END IF;

        BEGIN
            INSERT INTO neft_batch (settlement_date, window_no)
            VALUES (l_date, p_window_no)
            RETURNING batch_id INTO l_batch_id;
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN  -- another session built it after our check
                RAISE_APPLICATION_ERROR(neft_errors_pkg.c_batch_exists,
                    'Batch already built for ' || TO_CHAR(l_date, 'YYYY-MM-DD')
                    || ' window ' || p_window_no);
        END;

        -- item_seq follows arrival order; FORALL cannot use its index as a value,
        -- so the sequence numbers go in their own collection.
        l_count := l_ids.COUNT;
        l_seqs.EXTEND(l_count);
        FOR i IN 1 .. l_count LOOP
            l_seqs(i) := i;
            l_total   := l_total + l_amounts(i);
        END LOOP;

        FORALL i IN 1 .. l_count
            INSERT INTO neft_batch_item (batch_id, item_seq, txn_id, amount)
            VALUES (l_batch_id, l_seqs(i), l_ids(i), l_amounts(i));

        FORALL i IN 1 .. l_count
            UPDATE neft_txn SET status = 'BATCHED' WHERE txn_id = l_ids(i);

        UPDATE neft_batch
           SET item_count = l_count, total_amount = l_total
         WHERE batch_id = l_batch_id;

        neft_audit_pkg.log_event('BATCH', l_batch_id, 'BUILD', NULL, 'BUILT',
            l_count || ' items, total ' || TO_CHAR(l_total, 'FM999999999999990.00'));

        RETURN l_batch_id;
    END build_batch;

    -- ------------------------------------------------------------------
    PROCEDURE settle_batch (p_batch_id IN neft_batch.batch_id%TYPE) IS
        l_status neft_batch.status%TYPE;
        l_rows   PLS_INTEGER;
    BEGIN
        BEGIN
            SELECT status INTO l_status
              FROM neft_batch
             WHERE batch_id = p_batch_id
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(neft_errors_pkg.c_batch_not_found,
                    'Batch ' || p_batch_id || ' not found');
        END;

        IF l_status <> 'BUILT' THEN
            neft_audit_pkg.log_event('BATCH', p_batch_id, 'SETTLE_REJECTED', l_status, 'SETTLED',
                'Batch is not in BUILT state');
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_invalid_state,
                'Batch ' || p_batch_id || ' is ' || l_status || ', expected BUILT');
        END IF;

        UPDATE neft_txn
           SET status = 'SETTLED'
         WHERE status = 'BATCHED'
           AND txn_id IN (SELECT txn_id FROM neft_batch_item WHERE batch_id = p_batch_id);
        l_rows := SQL%ROWCOUNT;

        UPDATE neft_batch SET status = 'SETTLED' WHERE batch_id = p_batch_id;

        neft_audit_pkg.log_event('BATCH', p_batch_id, 'SETTLE', 'BUILT', 'SETTLED',
            l_rows || ' credits settled');
    END settle_batch;

    -- ------------------------------------------------------------------
    PROCEDURE return_txn (
        p_utr         IN neft_txn.utr%TYPE,
        p_reason_code IN neft_txn.return_reason%TYPE
    ) IS
        l_txn_id neft_txn.txn_id%TYPE;
        l_status neft_txn.status%TYPE;
        l_known  PLS_INTEGER;
    BEGIN
        BEGIN
            SELECT txn_id, status INTO l_txn_id, l_status
              FROM neft_txn
             WHERE utr = p_utr
               FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(neft_errors_pkg.c_txn_not_found,
                    'Transaction ' || p_utr || ' not found');
        END;

        SELECT COUNT(*) INTO l_known
          FROM neft_return_reason
         WHERE reason_code = p_reason_code;
        IF l_known = 0 THEN
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_bad_reason,
                'Unknown return reason ' || NVL(p_reason_code, 'NULL'));
        END IF;

        IF l_status <> 'SETTLED' THEN
            neft_audit_pkg.log_event('TXN', l_txn_id, 'RETURN_REJECTED', l_status, 'RETURNED',
                'Only SETTLED credits can be returned');
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_invalid_state,
                'Transaction ' || p_utr || ' is ' || l_status || ', expected SETTLED');
        END IF;

        UPDATE neft_txn
           SET status = 'RETURNED', return_reason = p_reason_code
         WHERE txn_id = l_txn_id;

        neft_audit_pkg.log_event('TXN', l_txn_id, 'RETURN', 'SETTLED', 'RETURNED',
            'Reason ' || p_reason_code);
    END return_txn;

END neft_batch_pkg;
/
