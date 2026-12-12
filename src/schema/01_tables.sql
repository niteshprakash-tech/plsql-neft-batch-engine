-- =====================================================================
-- NEFT batch engine: core tables
-- All keys are identity columns (Oracle 12c+). Data is synthetic only.
-- =====================================================================

-- Return reason codes (ISO 20022 style status reason codes)
CREATE TABLE neft_return_reason (
    reason_code   VARCHAR2(4)   NOT NULL,
    description   VARCHAR2(100) NOT NULL,
    CONSTRAINT neft_return_reason_pk PRIMARY KEY (reason_code)
);

-- One batch per settlement date and half-hourly window (1..48)
CREATE TABLE neft_batch (
    batch_id         NUMBER GENERATED ALWAYS AS IDENTITY,
    settlement_date  DATE          NOT NULL,
    window_no        NUMBER(2)     NOT NULL,
    status           VARCHAR2(10)  DEFAULT 'BUILT' NOT NULL,
    item_count       NUMBER(9)     DEFAULT 0 NOT NULL,
    total_amount     NUMBER(17,2)  DEFAULT 0 NOT NULL,
    created_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    settled_at       TIMESTAMP,
    CONSTRAINT neft_batch_pk        PRIMARY KEY (batch_id),
    CONSTRAINT neft_batch_window_uk UNIQUE (settlement_date, window_no),
    CONSTRAINT neft_batch_window_ck CHECK (window_no BETWEEN 1 AND 48),
    CONSTRAINT neft_batch_status_ck CHECK (status IN ('BUILT', 'SETTLED')),
    CONSTRAINT neft_batch_date_ck   CHECK (settlement_date = TRUNC(settlement_date))
);

-- Individual credit instructions
CREATE TABLE neft_txn (
    txn_id            NUMBER GENERATED ALWAYS AS IDENTITY,
    utr               VARCHAR2(22)  NOT NULL,
    sender_ifsc       VARCHAR2(11)  NOT NULL,
    sender_account    VARCHAR2(20)  NOT NULL,
    benef_ifsc        VARCHAR2(11)  NOT NULL,
    benef_account     VARCHAR2(20)  NOT NULL,
    benef_name        VARCHAR2(70)  NOT NULL,
    amount            NUMBER(15,2)  NOT NULL,
    received_at       TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    status            VARCHAR2(10)  DEFAULT 'PENDING' NOT NULL,
    return_reason     VARCHAR2(4),
    updated_at        TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT neft_txn_pk        PRIMARY KEY (txn_id),
    CONSTRAINT neft_txn_utr_uk    UNIQUE (utr),
    CONSTRAINT neft_txn_amount_ck CHECK (amount > 0),
    CONSTRAINT neft_txn_status_ck CHECK (status IN ('PENDING', 'BATCHED', 'SETTLED', 'RETURNED')),
    CONSTRAINT neft_txn_ifsc_ck   CHECK (REGEXP_LIKE(sender_ifsc, '^[A-Z]{4}0[A-Z0-9]{6}$')
                                     AND REGEXP_LIKE(benef_ifsc,  '^[A-Z]{4}0[A-Z0-9]{6}$')),
    CONSTRAINT neft_txn_return_ck CHECK ((status = 'RETURNED' AND return_reason IS NOT NULL)
                                      OR (status <> 'RETURNED' AND return_reason IS NULL)),
    CONSTRAINT neft_txn_reason_fk FOREIGN KEY (return_reason)
        REFERENCES neft_return_reason (reason_code)
);

CREATE INDEX neft_txn_status_ix ON neft_txn (status, received_at);

-- Which transactions went into which batch (a txn is batched at most once)
CREATE TABLE neft_batch_item (
    batch_id   NUMBER        NOT NULL,
    item_seq   NUMBER(9)     NOT NULL,
    txn_id     NUMBER        NOT NULL,
    amount     NUMBER(15,2)  NOT NULL,
    CONSTRAINT neft_batch_item_pk    PRIMARY KEY (batch_id, item_seq),
    CONSTRAINT neft_batch_item_txn_uk UNIQUE (txn_id),
    CONSTRAINT neft_batch_item_b_fk  FOREIGN KEY (batch_id) REFERENCES neft_batch (batch_id),
    CONSTRAINT neft_batch_item_t_fk  FOREIGN KEY (txn_id)   REFERENCES neft_txn (txn_id)
);

-- Audit trail, written by neft_audit_pkg in an autonomous transaction
CREATE TABLE neft_audit_log (
    audit_id     NUMBER GENERATED ALWAYS AS IDENTITY,
    entity_type  VARCHAR2(10)   NOT NULL,
    entity_id    NUMBER         NOT NULL,
    action       VARCHAR2(20)   NOT NULL,
    old_status   VARCHAR2(10),
    new_status   VARCHAR2(10),
    message      VARCHAR2(400),
    logged_by    VARCHAR2(128)  DEFAULT USER NOT NULL,
    logged_at    TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT neft_audit_log_pk   PRIMARY KEY (audit_id),
    CONSTRAINT neft_audit_entity_ck CHECK (entity_type IN ('TXN', 'BATCH'))
);

CREATE INDEX neft_audit_entity_ix ON neft_audit_log (entity_type, entity_id);
