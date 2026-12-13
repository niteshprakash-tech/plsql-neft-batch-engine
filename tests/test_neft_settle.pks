CREATE OR REPLACE PACKAGE test_neft_settle AUTHID DEFINER AS
    --%suite(neft_batch_pkg.settle_batch)

    --%test(settles the batch and every credit in it, stamps settled_at)
    PROCEDURE settles_batch_and_credits;

    --%test(leaves credits outside the batch untouched)
    PROCEDURE leaves_other_credits;

    --%test(settling twice raises e_invalid_state and audits the rejection)
    PROCEDURE rejects_second_settle;

    --%test(unknown batch raises e_batch_not_found)
    --%throws(-20101)
    PROCEDURE rejects_unknown_batch;

    --%test(trigger blocks a direct SETTLED -> BUILT update on the batch)
    --%throws(-20102)
    PROCEDURE trigger_blocks_batch_reopen;
END test_neft_settle;
/
