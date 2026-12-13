CREATE OR REPLACE PACKAGE BODY test_neft_build AS

    c_day CONSTANT DATE := test_neft_data.c_day;

    PROCEDURE window_for_boundaries IS
    BEGIN
        ut.expect(neft_batch_pkg.window_for(TIMESTAMP '2025-03-03 00:00:00')).to_equal(1);
        ut.expect(neft_batch_pkg.window_for(TIMESTAMP '2025-03-03 00:29:59')).to_equal(1);
        ut.expect(neft_batch_pkg.window_for(TIMESTAMP '2025-03-03 00:30:00')).to_equal(2);
        ut.expect(neft_batch_pkg.window_for(TIMESTAMP '2025-03-03 10:05:00')).to_equal(21);
        ut.expect(neft_batch_pkg.window_for(TIMESTAMP '2025-03-03 23:59:00')).to_equal(48);
    END window_for_boundaries;

    PROCEDURE window_cutoff_value IS
    BEGIN
        ut.expect(neft_batch_pkg.window_cutoff(c_day, 21))
            .to_equal(TIMESTAMP '2025-03-03 10:30:00');
        ut.expect(neft_batch_pkg.window_cutoff(c_day, 48))
            .to_equal(TIMESTAMP '2025-03-04 00:00:00');
    END window_cutoff_value;

    PROCEDURE rejects_bad_window IS
        l_id NUMBER;
    BEGIN
        l_id := neft_batch_pkg.build_batch(c_day, 49);
    END rejects_bad_window;

    PROCEDURE rejects_empty_window IS
        l_id NUMBER;
    BEGIN
        l_id := neft_batch_pkg.build_batch(c_day, 1);
    END rejects_empty_window;

    PROCEDURE builds_window IS
        l_batch_id NUMBER := test_neft_data.built_batch;  -- DML: not callable from SQL
        l_batch    neft_batch%ROWTYPE;
    BEGIN
        SELECT * INTO l_batch FROM neft_batch WHERE batch_id = l_batch_id;

        ut.expect(l_batch.status).to_equal('BUILT');
        ut.expect(l_batch.item_count).to_equal(2);
        ut.expect(l_batch.total_amount).to_equal(3999.50);
        ut.expect(test_neft_data.txn_status('UT00000000000000000001')).to_equal('BATCHED');
        ut.expect(test_neft_data.txn_status('UT00000000000000000003')).to_equal('PENDING');
    END builds_window;

    PROCEDURE carries_over_earlier_pending IS
        l_batch_id NUMBER;
        l_batch    neft_batch%ROWTYPE;
    BEGIN
        test_neft_data.add_txn('UT00000000000000000010', 100.00, '08:15');  -- window 17, never built
        test_neft_data.add_txn('UT00000000000000000011', 200.00, '10:10');  -- window 21

        l_batch_id := neft_batch_pkg.build_batch(c_day, 21);
        SELECT * INTO l_batch FROM neft_batch WHERE batch_id = l_batch_id;

        ut.expect(l_batch.item_count).to_equal(2);
        ut.expect(l_batch.total_amount).to_equal(300);
    END carries_over_earlier_pending;

    PROCEDURE items_in_arrival_order IS
        l_batch_id NUMBER;
        l_first    NUMBER;
        l_second   NUMBER;
    BEGIN
        -- inserted out of order on purpose
        test_neft_data.add_txn('UT00000000000000000021', 20.00, '10:25');
        test_neft_data.add_txn('UT00000000000000000020', 10.00, '10:01');
        l_batch_id := neft_batch_pkg.build_batch(c_day, 21);

        SELECT txn_id INTO l_first  FROM neft_batch_item WHERE batch_id = l_batch_id AND item_seq = 1;
        SELECT txn_id INTO l_second FROM neft_batch_item WHERE batch_id = l_batch_id AND item_seq = 2;
        ut.expect(l_first).to_equal(test_neft_data.txn_id('UT00000000000000000020'));
        ut.expect(l_second).to_equal(test_neft_data.txn_id('UT00000000000000000021'));
    END items_in_arrival_order;

    PROCEDURE rejects_duplicate_window IS
        l_id NUMBER;
    BEGIN
        l_id := test_neft_data.built_batch;
        test_neft_data.add_txn('UT00000000000000000030', 99.00, '10:29');
        l_id := neft_batch_pkg.build_batch(c_day, 21);
    END rejects_duplicate_window;

    PROCEDURE audits_build IS
        l_batch_id NUMBER := test_neft_data.built_batch;
    BEGIN
        ut.expect(test_neft_data.audit_count('BATCH', l_batch_id, 'BUILD')).to_equal(1);
    END audits_build;

END test_neft_build;
/
