CREATE OR REPLACE PACKAGE BODY test_neft_data AS

    PROCEDURE add_txn (
        p_utr    IN VARCHAR2,
        p_amount IN NUMBER,
        p_hhmi   IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO neft_txn (utr, sender_ifsc, sender_account, benef_ifsc,
                              benef_account, benef_name, amount, received_at)
        VALUES (p_utr, 'DEMO0000001', '100000000001', 'TEST0000002',
                '200000000002', 'Sample Beneficiary', p_amount,
                CAST(c_day AS TIMESTAMP)
                  + TO_DSINTERVAL('0 ' || p_hhmi || ':00'));
    END add_txn;

    FUNCTION built_batch RETURN neft_batch.batch_id%TYPE IS
    BEGIN
        add_txn('UT00000000000000000001', 1500.00, '10:05');
        add_txn('UT00000000000000000002', 2499.50, '10:20');
        add_txn('UT00000000000000000003',  750.25, '10:40');
        RETURN neft_batch_pkg.build_batch(c_day, 21);
    END built_batch;

    FUNCTION settled_batch RETURN neft_batch.batch_id%TYPE IS
        l_batch_id neft_batch.batch_id%TYPE;
    BEGIN
        l_batch_id := built_batch;
        neft_batch_pkg.settle_batch(l_batch_id);
        RETURN l_batch_id;
    END settled_batch;

    FUNCTION txn_status (p_utr IN VARCHAR2) RETURN neft_txn.status%TYPE IS
        l_status neft_txn.status%TYPE;
    BEGIN
        SELECT status INTO l_status FROM neft_txn WHERE utr = p_utr;
        RETURN l_status;
    END txn_status;

    FUNCTION audit_count (
        p_entity_type IN VARCHAR2,
        p_entity_id   IN NUMBER,
        p_action      IN VARCHAR2
    ) RETURN PLS_INTEGER IS
        l_n PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO l_n
          FROM neft_audit_log
         WHERE entity_type = p_entity_type
           AND entity_id   = p_entity_id
           AND action      = p_action;
        RETURN l_n;
    END audit_count;

    FUNCTION txn_id (p_utr IN VARCHAR2) RETURN neft_txn.txn_id%TYPE IS
        l_id neft_txn.txn_id%TYPE;
    BEGIN
        SELECT txn_id INTO l_id FROM neft_txn WHERE utr = p_utr;
        RETURN l_id;
    END txn_id;

END test_neft_data;
/
