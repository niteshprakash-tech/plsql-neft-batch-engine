CREATE OR REPLACE PACKAGE BODY test_neft_audit AS

    c_entity CONSTANT NUMBER := -424242;  -- no real batch or txn has a negative id

    FUNCTION rows_for (p_action IN VARCHAR2) RETURN PLS_INTEGER IS
    BEGIN
        RETURN test_neft_data.audit_count('BATCH', c_entity, p_action);
    END rows_for;

    PROCEDURE writes_row IS
        l_before PLS_INTEGER := rows_for('UT_WRITE');
        l_row    neft_audit_log%ROWTYPE;
    BEGIN
        neft_audit_pkg.log_event('BATCH', c_entity, 'UT_WRITE', 'BUILT', 'SETTLED', 'from utPLSQL');

        ut.expect(rows_for('UT_WRITE')).to_equal(l_before + 1);
        SELECT * INTO l_row FROM neft_audit_log
         WHERE audit_id = (SELECT MAX(audit_id) FROM neft_audit_log
                            WHERE entity_id = c_entity AND action = 'UT_WRITE');
        ut.expect(l_row.old_status).to_equal('BUILT');
        ut.expect(l_row.new_status).to_equal('SETTLED');
        ut.expect(l_row.logged_by).to_equal(USER);
    END writes_row;

    PROCEDURE survives_caller_rollback IS
        l_before PLS_INTEGER := rows_for('UT_ROLLBACK');
    BEGIN
        SAVEPOINT before_work;
        neft_audit_pkg.log_event('BATCH', c_entity, 'UT_ROLLBACK');
        ROLLBACK TO SAVEPOINT before_work;

        ut.expect(rows_for('UT_ROLLBACK')).to_equal(l_before + 1);
    END survives_caller_rollback;

    PROCEDURE truncates_long_message IS
        l_len PLS_INTEGER;
    BEGIN
        neft_audit_pkg.log_event('BATCH', c_entity, 'UT_LONG', p_message => RPAD('x', 1000, 'x'));

        SELECT LENGTH(message) INTO l_len FROM neft_audit_log
         WHERE audit_id = (SELECT MAX(audit_id) FROM neft_audit_log
                            WHERE entity_id = c_entity AND action = 'UT_LONG');
        ut.expect(l_len).to_equal(400);
    END truncates_long_message;

END test_neft_audit;
/
