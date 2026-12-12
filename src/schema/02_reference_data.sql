-- Return reason codes used by the engine (ISO 20022 ExternalStatusReason style)
INSERT INTO neft_return_reason VALUES ('AC01', 'Incorrect account number');
INSERT INTO neft_return_reason VALUES ('AC04', 'Closed account number');
INSERT INTO neft_return_reason VALUES ('AC06', 'Blocked account');
INSERT INTO neft_return_reason VALUES ('BE01', 'Beneficiary name does not match account');
INSERT INTO neft_return_reason VALUES ('AM05', 'Duplicate payment');
COMMIT;
