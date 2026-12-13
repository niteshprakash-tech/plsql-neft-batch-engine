-- Runs every utPLSQL suite in the current schema with the documentation
-- reporter. The calling script (CI) checks the summary line for failures.
SET SERVEROUTPUT ON SIZE UNLIMITED FEEDBACK OFF LINESIZE 200 PAGESIZE 0 TRIMSPOOL ON
WHENEVER SQLERROR EXIT FAILURE
BEGIN
    ut.run(ut_documentation_reporter(), a_color_console => FALSE);
END;
/
EXIT SUCCESS
