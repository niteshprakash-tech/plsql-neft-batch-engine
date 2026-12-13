CREATE OR REPLACE PACKAGE test_neft_build AUTHID DEFINER AS
    --%suite(neft_batch_pkg.build_batch: windows and batch building)

    --%test(window_for maps times to half-hourly windows 1..48)
    PROCEDURE window_for_boundaries;

    --%test(window_cutoff is settlement date + N * 30 minutes)
    PROCEDURE window_cutoff_value;

    --%test(window outside 1..48 raises e_invalid_window)
    --%throws(-20106)
    PROCEDURE rejects_bad_window;

    --%test(empty window raises e_no_pending)
    --%throws(-20103)
    PROCEDURE rejects_empty_window;

    --%test(picks only credits received before the cut-off, with count and total)
    PROCEDURE builds_window;

    --%test(credits left over from earlier windows are carried into the batch)
    PROCEDURE carries_over_earlier_pending;

    --%test(item_seq follows arrival order)
    PROCEDURE items_in_arrival_order;

    --%test(building the same window twice raises e_batch_exists)
    --%throws(-20107)
    PROCEDURE rejects_duplicate_window;

    --%test(writes a BUILD audit row)
    PROCEDURE audits_build;
END test_neft_build;
/
