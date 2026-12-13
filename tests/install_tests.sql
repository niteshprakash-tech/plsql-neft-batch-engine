-- Installs the utPLSQL test packages into the current schema.
-- Needs utPLSQL v3 installed in the database (public synonyms for ut, ut_runner).
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET ECHO OFF FEEDBACK ON
@@test_neft_data.pks
@@test_neft_data.pkb
@@test_neft_audit.pks
@@test_neft_audit.pkb
@@test_neft_build.pks
@@test_neft_build.pkb
@@test_neft_settle.pks
@@test_neft_settle.pkb
@@test_neft_return.pks
@@test_neft_return.pkb

-- CREATE OR REPLACE succeeds even with compile errors; fail loudly instead.
SET SERVEROUTPUT ON
DECLARE
    l_bad PLS_INTEGER;
BEGIN
    FOR e IN (SELECT name, type, line, text FROM user_errors
               WHERE name LIKE 'TEST\_NEFT\_%' ESCAPE '\' ORDER BY name, sequence) LOOP
        DBMS_OUTPUT.PUT_LINE(e.type || ' ' || e.name || ' line ' || e.line || ': ' || e.text);
    END LOOP;
    SELECT COUNT(*) INTO l_bad FROM user_objects
     WHERE object_name LIKE 'TEST\_NEFT\_%' ESCAPE '\' AND status <> 'VALID';
    IF l_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, l_bad || ' test object(s) failed to compile');
    END IF;
END;
/
EXIT SUCCESS
