-- Guards the batch life cycle (BUILT -> SETTLED only) and stamps settled_at.
CREATE OR REPLACE TRIGGER neft_batch_status_trg
    BEFORE UPDATE OF status ON neft_batch
    FOR EACH ROW
BEGIN
    IF :new.status <> :old.status THEN
        IF NOT (:old.status = 'BUILT' AND :new.status = 'SETTLED') THEN
            neft_audit_pkg.log_event('BATCH', :old.batch_id, 'TRANSITION_REJECTED',
                                     :old.status, :new.status, 'Illegal status transition');
            RAISE_APPLICATION_ERROR(neft_errors_pkg.c_invalid_state,
                'Batch ' || :old.batch_id || ': ' || :old.status || ' -> '
                || :new.status || ' is not allowed');
        END IF;
        :new.settled_at := SYSTIMESTAMP;
    END IF;
END;
/
