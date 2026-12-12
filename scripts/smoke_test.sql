-- End-to-end smoke test: build -> settle -> return, the named exceptions,
-- the trigger guards, and that audit rows survive a rollback.
-- Leaves no business data behind (everything is rolled back at the end).
-- Synthetic data only.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
    c_day      CONSTANT DATE := DATE '2026-01-05';
    l_batch_id neft_batch.batch_id%TYPE;
    l_batch    neft_batch%ROWTYPE;
    l_status   neft_txn.status%TYPE;
    l_reason   neft_txn.return_reason%TYPE;
    l_n        PLS_INTEGER;
    l_failures PLS_INTEGER := 0;

    PROCEDURE check_that (p_ok IN BOOLEAN, p_what IN VARCHAR2) IS
    BEGIN
        IF p_ok THEN
            DBMS_OUTPUT.PUT_LINE('ok   - ' || p_what);
        ELSE
            DBMS_OUTPUT.PUT_LINE('FAIL - ' || p_what);
            l_failures := l_failures + 1;
        END IF;
    END check_that;

    PROCEDURE add_txn (p_utr VARCHAR2, p_amount NUMBER, p_at VARCHAR2) IS
    BEGIN
        INSERT INTO neft_txn (utr, sender_ifsc, sender_account, benef_ifsc,
                              benef_account, benef_name, amount, received_at)
        VALUES (p_utr, 'DEMO0000001', '100000000001', 'TEST0000002',
                '200000000002', 'Sample Beneficiary', p_amount,
                TO_TIMESTAMP('2026-01-05 ' || p_at, 'YYYY-MM-DD HH24:MI'));
    END add_txn;
BEGIN
    -- window arithmetic
    check_that(neft_batch_pkg.window_for(TIMESTAMP '2026-01-05 00:00:00') = 1,  'window_for midnight = 1');
    check_that(neft_batch_pkg.window_for(TIMESTAMP '2026-01-05 10:05:00') = 21, 'window_for 10:05 = 21');
    check_that(neft_batch_pkg.window_for(TIMESTAMP '2026-01-05 23:59:00') = 48, 'window_for 23:59 = 48');

    BEGIN
        l_batch_id := neft_batch_pkg.build_batch(c_day, 49);
        check_that(FALSE, 'window 49 raises e_invalid_window');
    EXCEPTION WHEN neft_errors_pkg.e_invalid_window THEN
        check_that(TRUE,  'window 49 raises e_invalid_window');
    END;

    BEGIN
        l_batch_id := neft_batch_pkg.build_batch(c_day, 1);
        check_that(FALSE, 'empty window raises e_no_pending');
    EXCEPTION WHEN neft_errors_pkg.e_no_pending THEN
        check_that(TRUE,  'empty window raises e_no_pending');
    END;

    add_txn('SMOKE00000000000000001', 1500.00, '10:05');
    add_txn('SMOKE00000000000000002', 2499.50, '10:20');
    add_txn('SMOKE00000000000000003',  750.25, '10:40');   -- next window

    -- build: only the two credits received before 10:30 go into window 21
    l_batch_id := neft_batch_pkg.build_batch(c_day, 21);
    SELECT * INTO l_batch FROM neft_batch WHERE batch_id = l_batch_id;
    check_that(l_batch.item_count = 2,          'batch has 2 items');
    check_that(l_batch.total_amount = 3999.50,  'batch total is 3999.50');
    SELECT status INTO l_status FROM neft_txn WHERE utr = 'SMOKE00000000000000003';
    check_that(l_status = 'PENDING',            'late credit stays PENDING');

    -- same window twice
    BEGIN
        l_batch_id := neft_batch_pkg.build_batch(c_day, 21);
        check_that(FALSE, 'second build of window 21 raises e_batch_exists');
    EXCEPTION WHEN neft_errors_pkg.e_batch_exists THEN
        check_that(TRUE,  'second build of window 21 raises e_batch_exists');
    END;
    SELECT MAX(batch_id) INTO l_batch_id FROM neft_batch
     WHERE settlement_date = c_day AND window_no = 21;

    -- settle
    neft_batch_pkg.settle_batch(l_batch_id);
    SELECT * INTO l_batch FROM neft_batch WHERE batch_id = l_batch_id;
    check_that(l_batch.status = 'SETTLED' AND l_batch.settled_at IS NOT NULL,
               'batch SETTLED with settled_at stamped');
    SELECT COUNT(*) INTO l_n FROM neft_txn t JOIN neft_batch_item i ON i.txn_id = t.txn_id
     WHERE i.batch_id = l_batch_id AND t.status = 'SETTLED';
    check_that(l_n = 2, 'both credits SETTLED');

    BEGIN
        neft_batch_pkg.settle_batch(l_batch_id);
        check_that(FALSE, 'settling twice raises e_invalid_state');
    EXCEPTION WHEN neft_errors_pkg.e_invalid_state THEN
        check_that(TRUE,  'settling twice raises e_invalid_state');
    END;

    -- return
    neft_batch_pkg.return_txn('SMOKE00000000000000001', 'AC01');
    SELECT status, return_reason INTO l_status, l_reason
      FROM neft_txn WHERE utr = 'SMOKE00000000000000001';
    check_that(l_status = 'RETURNED' AND l_reason = 'AC01', 'credit RETURNED with AC01');

    BEGIN
        neft_batch_pkg.return_txn('SMOKE00000000000000002', 'ZZ99');
        check_that(FALSE, 'unknown reason raises e_bad_reason');
    EXCEPTION WHEN neft_errors_pkg.e_bad_reason THEN
        check_that(TRUE,  'unknown reason raises e_bad_reason');
    END;

    BEGIN
        neft_batch_pkg.return_txn('SMOKE00000000000000003', 'AC01');
        check_that(FALSE, 'returning a PENDING credit raises e_invalid_state');
    EXCEPTION WHEN neft_errors_pkg.e_invalid_state THEN
        check_that(TRUE,  'returning a PENDING credit raises e_invalid_state');
    END;

    -- trigger guard on a direct UPDATE
    BEGIN
        UPDATE neft_txn SET status = 'PENDING' WHERE utr = 'SMOKE00000000000000002';
        check_that(FALSE, 'trigger blocks SETTLED -> PENDING');
    EXCEPTION WHEN neft_errors_pkg.e_invalid_state THEN
        check_that(TRUE,  'trigger blocks SETTLED -> PENDING');
    END;

    BEGIN
        neft_batch_pkg.settle_batch(-1);
        check_that(FALSE, 'unknown batch raises e_batch_not_found');
    EXCEPTION WHEN neft_errors_pkg.e_batch_not_found THEN
        check_that(TRUE,  'unknown batch raises e_batch_not_found');
    END;

    -- roll back the business work: the audit trail must still be there
    ROLLBACK;
    SELECT COUNT(*) INTO l_n FROM neft_batch WHERE batch_id = l_batch_id;
    check_that(l_n = 0, 'rollback removed the batch');
    SELECT COUNT(*) INTO l_n FROM neft_audit_log
     WHERE entity_type = 'BATCH' AND entity_id = l_batch_id AND action IN ('BUILD', 'SETTLE');
    check_that(l_n = 2, 'BUILD and SETTLE audit rows survived the rollback');

    IF l_failures > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, l_failures || ' smoke check(s) failed');
    END IF;
    DBMS_OUTPUT.PUT_LINE('All smoke checks passed');
END;
/
EXIT SUCCESS
