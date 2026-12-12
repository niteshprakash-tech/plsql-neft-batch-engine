-- Smoke check used by CI: fails if any object is invalid or a table is missing.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF
DECLARE
    l_tables  PLS_INTEGER;
    l_invalid PLS_INTEGER;
    l_code    PLS_INTEGER;
BEGIN
    FOR e IN (SELECT name, type, line, text FROM user_errors ORDER BY name, sequence) LOOP
        DBMS_OUTPUT.PUT_LINE(e.type || ' ' || e.name || ' line ' || e.line || ': ' || e.text);
    END LOOP;
    -- code objects: 3 package specs, 2 package bodies, 2 triggers
    SELECT COUNT(*) INTO l_code FROM user_objects
     WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'TRIGGER')
       AND object_name LIKE 'NEFT\_%' ESCAPE '\';
    SELECT COUNT(*) INTO l_tables FROM user_tables
     WHERE table_name IN ('NEFT_BATCH_ITEM', 'NEFT_AUDIT_LOG', 'NEFT_TXN',
                          'NEFT_BATCH', 'NEFT_RETURN_REASON');
    SELECT COUNT(*) INTO l_invalid FROM user_objects
     WHERE status <> 'VALID' AND object_name LIKE 'NEFT\_%' ESCAPE '\';
    DBMS_OUTPUT.PUT_LINE('tables=' || l_tables || ' code_objects=' || l_code
                         || ' invalid=' || l_invalid);
    IF l_tables <> 5 OR l_code <> 7 OR l_invalid > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, 'Install check failed');
    END IF;
END;
/
EXIT SUCCESS
