CREATE OR REPLACE PACKAGE BODY neft_audit_pkg AS

    PROCEDURE log_event (
        p_entity_type IN neft_audit_log.entity_type%TYPE,
        p_entity_id   IN neft_audit_log.entity_id%TYPE,
        p_action      IN neft_audit_log.action%TYPE,
        p_old_status  IN neft_audit_log.old_status%TYPE DEFAULT NULL,
        p_new_status  IN neft_audit_log.new_status%TYPE DEFAULT NULL,
        p_message     IN VARCHAR2                       DEFAULT NULL
    ) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        INSERT INTO neft_audit_log
               (entity_type, entity_id, action, old_status, new_status, message)
        VALUES (p_entity_type, p_entity_id, p_action, p_old_status, p_new_status,
                SUBSTR(p_message, 1, 400));
        COMMIT;  -- commits only this autonomous transaction
    END log_event;

END neft_audit_pkg;
/
