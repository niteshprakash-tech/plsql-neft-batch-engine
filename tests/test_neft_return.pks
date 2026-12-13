CREATE OR REPLACE PACKAGE test_neft_return AUTHID DEFINER AS
    --%suite(neft_batch_pkg.return_txn and the transaction status trigger)

    --%test(returns a settled credit with its reason code and audits it)
    PROCEDURE returns_settled_credit;

    --%test(unknown reason code raises e_bad_reason)
    --%throws(-20105)
    PROCEDURE rejects_unknown_reason;

    --%test(returning a credit that is not SETTLED raises e_invalid_state)
    --%throws(-20102)
    PROCEDURE rejects_unsettled_credit;

    --%test(unknown UTR raises e_txn_not_found)
    --%throws(-20104)
    PROCEDURE rejects_unknown_utr;

    --%test(trigger blocks SETTLED -> PENDING and the rejection is audited)
    PROCEDURE trigger_blocks_backwards_move;

    --%test(trigger stamps updated_at; a caller cannot back-date it)
    PROCEDURE trigger_stamps_updated_at;
END test_neft_return;
/
