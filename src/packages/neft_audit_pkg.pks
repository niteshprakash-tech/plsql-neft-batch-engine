-- Audit logger. Writes in an autonomous transaction, so an audit row is
-- kept even when the caller's business transaction later rolls back
-- (which is exactly when you most want to know what was attempted).
CREATE OR REPLACE PACKAGE neft_audit_pkg AUTHID DEFINER AS

    PROCEDURE log_event (
        p_entity_type IN neft_audit_log.entity_type%TYPE,
        p_entity_id   IN neft_audit_log.entity_id%TYPE,
        p_action      IN neft_audit_log.action%TYPE,
        p_old_status  IN neft_audit_log.old_status%TYPE DEFAULT NULL,
        p_new_status  IN neft_audit_log.new_status%TYPE DEFAULT NULL,
        p_message     IN VARCHAR2                       DEFAULT NULL
    );

END neft_audit_pkg;
/
