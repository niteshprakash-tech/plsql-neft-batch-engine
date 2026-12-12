-- Guards the transaction life cycle and stamps updated_at.
-- Allowed: PENDING -> BATCHED -> SETTLED -> RETURNED. Anything else is
-- audited (autonomously, so the record survives) and rejected.
CREATE OR REPLACE TRIGGER neft_txn_status_trg
    BEFORE UPDATE ON neft_txn
    FOR EACH ROW
BEGIN
    IF :new.status <> :old.status
       AND NOT (   (:old.status = 'PENDING' AND :new.status = 'BATCHED')
                OR (:old.status = 'BATCHED' AND :new.status = 'SETTLED')
                OR (:old.status = 'SETTLED' AND :new.status = 'RETURNED'))
    THEN
        neft_audit_pkg.log_event('TXN', :old.txn_id, 'TRANSITION_REJECTED',
                                 :old.status, :new.status, 'Illegal status transition');
        RAISE_APPLICATION_ERROR(neft_errors_pkg.c_invalid_state,
            'Transaction ' || :old.utr || ': ' || :old.status || ' -> '
            || :new.status || ' is not allowed');
    END IF;

    :new.updated_at := SYSTIMESTAMP;
END;
/
