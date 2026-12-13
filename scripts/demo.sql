-- Demo: one business day of synthetic NEFT credits through the engine.
--   load 7 credits -> build window 21 -> settle -> build window 22 -> settle
--   -> return one credit -> print batches, credits and the audit trail
--   -> ROLLBACK, then show the audit trail is still there.
-- Usage: sqlplus -S user/pw@db @scripts/demo.sql   (needs src/install.sql first)
-- All data is synthetic; nothing is left behind except audit rows.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED FEEDBACK OFF LINESIZE 200 TAB OFF
DECLARE
    c_day    CONSTANT DATE := DATE '2026-01-05';
    l_b21    neft_batch.batch_id%TYPE;
    l_b22    neft_batch.batch_id%TYPE;
    l_first_audit neft_audit_log.audit_id%TYPE;
    l_n      PLS_INTEGER;

    PROCEDURE add_txn (p_utr VARCHAR2, p_benef VARCHAR2, p_amount NUMBER, p_at VARCHAR2) IS
    BEGIN
        INSERT INTO neft_txn (utr, sender_ifsc, sender_account, benef_ifsc,
                              benef_account, benef_name, amount, received_at)
        VALUES (p_utr, 'DEMO0000001', '100000000001', 'TEST0000002',
                '2000000000' || SUBSTR(p_utr, -2), p_benef, p_amount,
                TO_TIMESTAMP('2026-01-05 ' || p_at, 'YYYY-MM-DD HH24:MI'));
    END add_txn;

    PROCEDURE say (p_text VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(p_text);
    END say;

    PROCEDURE show_batch (p_id NUMBER) IS
        b neft_batch%ROWTYPE;
    BEGIN
        SELECT * INTO b FROM neft_batch WHERE batch_id = p_id;
        say('  window ' || LPAD(b.window_no, 2) || '  ' || RPAD(b.status, 8)
            || LPAD(b.item_count, 3) || ' credits  total '
            || LPAD(TO_CHAR(b.total_amount, 'FM999,999,990.00'), 12));
    END show_batch;
BEGIN
    SELECT NVL(MAX(audit_id), 0) INTO l_first_audit FROM neft_audit_log;

    say('== Load 7 synthetic credits received on 2026-01-05');
    add_txn('DEMO00000000000000001', 'Asha Traders',      12500.00, '09:52');  -- earlier window, never built
    add_txn('DEMO00000000000000002', 'Blue River Foods',   4800.75, '10:03');
    add_txn('DEMO00000000000000003', 'Chandra Textiles',  98000.00, '10:17');
    add_txn('DEMO00000000000000004', 'Delta Hardware',      350.00, '10:29');
    add_txn('DEMO00000000000000005', 'Evergreen Clinic',   7200.00, '10:31');
    add_txn('DEMO00000000000000006', 'Fern Book House',    1999.99, '10:44');
    add_txn('DEMO00000000000000007', 'Gulmohar Stores',   15000.00, '11:02');  -- after window 22

    say('== Build and settle window 21 (cut-off 10:30)');
    l_b21 := neft_batch_pkg.build_batch(c_day, 21);
    neft_batch_pkg.settle_batch(l_b21);

    say('== Build and settle window 22 (cut-off 11:00)');
    l_b22 := neft_batch_pkg.build_batch(c_day, 22);
    neft_batch_pkg.settle_batch(l_b22);

    say('== Return one credit: AC04 (closed account)');
    neft_batch_pkg.return_txn('DEMO00000000000000004', 'AC04');

    say('== Try to settle window 21 again (must be refused)');
    BEGIN
        neft_batch_pkg.settle_batch(l_b21);
    EXCEPTION
        WHEN neft_errors_pkg.e_invalid_state THEN
            say('  refused: ' || SQLERRM);
    END;

    say('');
    say('Batches');
    show_batch(l_b21);
    show_batch(l_b22);

    say('');
    say('Credits');
    FOR t IN (SELECT t.utr, t.benef_name, t.amount, t.status, t.return_reason,
                     i.batch_id
                FROM neft_txn t LEFT JOIN neft_batch_item i ON i.txn_id = t.txn_id
               WHERE t.utr LIKE 'DEMO%' ORDER BY t.received_at) LOOP
        say('  ' || t.utr || '  ' || RPAD(t.benef_name, 18)
            || LPAD(TO_CHAR(t.amount, 'FM999,990.00'), 11) || '  '
            || RPAD(t.status, 9)
            || CASE WHEN t.batch_id = l_b21 THEN 'w21'
                    WHEN t.batch_id = l_b22 THEN 'w22' ELSE '   ' END
            || CASE WHEN t.return_reason IS NOT NULL THEN '  reason ' || t.return_reason END);
    END LOOP;

    say('');
    say('Audit trail');
    FOR a IN (SELECT entity_type, action, old_status, new_status, message
                FROM neft_audit_log WHERE audit_id > l_first_audit ORDER BY audit_id) LOOP
        say('  ' || RPAD(a.entity_type, 6) || RPAD(a.action, 16)
            || RPAD(NVL(a.old_status, '-') || ' -> ' || a.new_status, 22) || a.message);
    END LOOP;

    ROLLBACK;
    SELECT COUNT(*) INTO l_n FROM neft_batch WHERE batch_id IN (l_b21, l_b22);
    say('');
    say('After ROLLBACK: ' || l_n || ' demo batches left');
    SELECT COUNT(*) INTO l_n FROM neft_audit_log WHERE audit_id > l_first_audit;
    say('After ROLLBACK: ' || l_n || ' audit rows kept (autonomous transaction)');
END;
/
EXIT SUCCESS
