-- Drops every object created by install.sql (safe to re-run).
SET FEEDBACK OFF
BEGIN
    FOR o IN (SELECT object_name, object_type
                FROM user_objects
               WHERE object_type IN ('PACKAGE', 'TRIGGER')
                 AND object_name LIKE 'NEFT\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'DROP ' || o.object_type || ' ' || o.object_name;
    END LOOP;
    FOR t IN (SELECT table_name FROM user_tables
               WHERE table_name IN ('NEFT_BATCH_ITEM', 'NEFT_AUDIT_LOG', 'NEFT_TXN',
                                    'NEFT_BATCH', 'NEFT_RETURN_REASON')
               ORDER BY DECODE(table_name, 'NEFT_BATCH_ITEM', 1, 'NEFT_AUDIT_LOG', 2,
                                           'NEFT_TXN', 3, 'NEFT_BATCH', 4, 5)) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
    END LOOP;
END;
/
SET FEEDBACK ON
