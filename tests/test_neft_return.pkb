CREATE OR REPLACE PACKAGE BODY test_neft_return AS

    c_utr CONSTANT VARCHAR2(22) := 'UT00000000000000000001';

    PROCEDURE returns_settled_credit IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
        l_reason   neft_txn.return_reason%TYPE;
    BEGIN
        neft_batch_pkg.return_txn(c_utr, 'AC01');

        SELECT return_reason INTO l_reason FROM neft_txn WHERE utr = c_utr;
        ut.expect(test_neft_data.txn_status(c_utr)).to_equal('RETURNED');
        ut.expect(l_reason).to_equal('AC01');
        ut.expect(test_neft_data.audit_count('TXN', test_neft_data.txn_id(c_utr), 'RETURN'))
            .to_equal(1);
    END returns_settled_credit;

    PROCEDURE rejects_unknown_reason IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
    BEGIN
        neft_batch_pkg.return_txn(c_utr, 'ZZ99');
    END rejects_unknown_reason;

    PROCEDURE rejects_unsettled_credit IS
        l_batch_id NUMBER := test_neft_data.built_batch;  -- built, not settled
    BEGIN
        neft_batch_pkg.return_txn(c_utr, 'AC01');
    END rejects_unsettled_credit;

    PROCEDURE rejects_unknown_utr IS
    BEGIN
        neft_batch_pkg.return_txn('NOSUCHUTR0000000000000', 'AC01');
    END rejects_unknown_utr;

    PROCEDURE trigger_blocks_backwards_move IS
        l_batch_id NUMBER := test_neft_data.settled_batch;
        l_code     NUMBER;
    BEGIN
        BEGIN
            UPDATE neft_txn SET status = 'PENDING' WHERE utr = c_utr;
        EXCEPTION
            WHEN neft_errors_pkg.e_invalid_state THEN
                l_code := SQLCODE;
        END;
        ut.expect(l_code).to_equal(neft_errors_pkg.c_invalid_state);
        ut.expect(test_neft_data.txn_status(c_utr)).to_equal('SETTLED');
        ut.expect(test_neft_data.audit_count('TXN', test_neft_data.txn_id(c_utr),
                                             'TRANSITION_REJECTED')).to_equal(1);
    END trigger_blocks_backwards_move;

    PROCEDURE trigger_stamps_updated_at IS
        l_stamp TIMESTAMP;
    BEGIN
        test_neft_data.add_txn(c_utr, 10.00, '10:05');
        -- a caller cannot back-date the change: the trigger overwrites it
        UPDATE neft_txn SET updated_at = TIMESTAMP '2000-01-01 00:00:00' WHERE utr = c_utr;
        SELECT updated_at INTO l_stamp FROM neft_txn WHERE utr = c_utr;

        ut.expect(l_stamp).to_be_greater_than(CAST(SYSTIMESTAMP - INTERVAL '1' MINUTE AS TIMESTAMP));
    END trigger_stamps_updated_at;

END test_neft_return;
/
