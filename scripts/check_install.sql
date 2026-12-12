-- Smoke check used by CI: fails if any object is invalid or a table is missing.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
    l_tables  PLS_INTEGER;
    l_invalid PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO l_tables FROM user_tables
     WHERE table_name IN ('NEFT_BATCH_ITEM', 'NEFT_AUDIT_LOG', 'NEFT_TXN',
                          'NEFT_BATCH', 'NEFT_RETURN_REASON');
    SELECT COUNT(*) INTO l_invalid FROM user_objects
     WHERE status <> 'VALID' AND object_name LIKE 'NEFT\_%' ESCAPE '\';
    DBMS_OUTPUT.PUT_LINE('tables=' || l_tables || ' invalid=' || l_invalid);
    IF l_tables <> 5 OR l_invalid > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, 'Install check failed');
    END IF;
END;
/
EXIT SUCCESS
