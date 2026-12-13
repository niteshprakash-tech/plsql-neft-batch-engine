CREATE OR REPLACE PACKAGE BODY test_neft_settle AS

    PROCEDURE settles_batch_and_credits IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
        l_batch    neft_batch%ROWTYPE;
    BEGIN
        SELECT * INTO l_batch FROM neft_batch WHERE batch_id = l_batch_id;
        ut.expect(l_batch.status).to_equal('SETTLED');
        ut.expect(l_batch.settled_at).to_be_not_null();
        ut.expect(test_neft_data.txn_status('UT00000000000000000001')).to_equal('SETTLED');
        ut.expect(test_neft_data.txn_status('UT00000000000000000002')).to_equal('SETTLED');
        ut.expect(test_neft_data.audit_count('BATCH', l_batch_id, 'SETTLE')).to_equal(1);
    END settles_batch_and_credits;

    PROCEDURE leaves_other_credits IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
    BEGIN
        ut.expect(test_neft_data.txn_status('UT00000000000000000003')).to_equal('PENDING');
    END leaves_other_credits;

    PROCEDURE rejects_second_settle IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
        l_code     NUMBER;
    BEGIN
        BEGIN
            neft_batch_pkg.settle_batch(l_batch_id);
        EXCEPTION
            WHEN neft_errors_pkg.e_invalid_state THEN
                l_code := SQLCODE;
        END;
        ut.expect(l_code).to_equal(neft_errors_pkg.c_invalid_state);
        ut.expect(test_neft_data.audit_count('BATCH', l_batch_id, 'SETTLE_REJECTED')).to_equal(1);
    END rejects_second_settle;

    PROCEDURE rejects_unknown_batch IS
    BEGIN
        neft_batch_pkg.settle_batch(-1);
    END rejects_unknown_batch;

    PROCEDURE trigger_blocks_batch_reopen IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
    BEGIN
        UPDATE neft_batch SET status = 'BUILT' WHERE batch_id = l_batch_id;
    END trigger_blocks_batch_reopen;

END test_neft_settle;
/
