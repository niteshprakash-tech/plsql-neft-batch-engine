CREATE OR REPLACE PACKAGE test_neft_audit AUTHID DEFINER AS
    --%suite(neft_audit_pkg: autonomous audit logger)

    --%test(writes one row with the given entity, action and statuses)
    PROCEDURE writes_row;

    --%test(row survives a rollback of the calling transaction)
    PROCEDURE survives_caller_rollback;

    --%test(long messages are cut to 400 characters instead of failing)
    PROCEDURE truncates_long_message;
END test_neft_audit;
/
