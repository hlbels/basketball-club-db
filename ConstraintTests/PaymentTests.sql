USE upc353_2;

DROP PROCEDURE IF EXISTS test_payment_max_installments_insert;

DELIMITER $$
-- test to make sure the fifth payment is rejected towards a membership year
CREATE PROCEDURE test_payment_max_installments_insert()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_TestStarted BOOLEAN DEFAULT FALSE;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        IF v_TestStarted = TRUE AND
           v_ErrorMessage = 'A maximum of 4 installments per membership year is allowed'
        THEN
            SELECT 'PASS' AS Result, v_ErrorMessage AS Message;
        ELSE
            SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
        END IF;
    END;

    START TRANSACTION;

    -- Create postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea
        WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Find an unused SSN.
    WHILE EXISTS (
        SELECT 1 FROM Person WHERE SSN = v_SSN
    ) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    -- Create a new person.
    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES
        ('Test', 'Payment', '1990-01-01', v_SSN,
         '5140000001', 'payment.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a club member.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PersonID, '2026-01-01', 'Male');

    SET v_MemberNo = LAST_INSERT_ID();

    -- Insert four valid installments.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, '2026-01-01', 2026, 40.00, 'Cash'),
        (v_MemberNo, '2026-02-01', 2026, 40.00, 'Cash'),
        (v_MemberNo, '2026-03-01', 2026, 40.00, 'Debit'),
        (v_MemberNo, '2026-04-01', 2026, 40.00, 'Credit');

    -- TEST: Attempt to insert a fifth installment.
    SET v_TestStarted = TRUE;

    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, '2026-05-01', 2026, 40.00, 'Cash');

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'A fifth installment was accepted' AS Message;

END$$

DELIMITER ;

CALL test_payment_max_installments_insert();

DROP PROCEDURE IF EXISTS test_payment_max_installments_insert;





USE upc353_2;

DROP PROCEDURE IF EXISTS test_payment_max_installments_update;

DELIMITER $$
-- test to see, if the system rejects a fifth payment towards a membership year after update
-- at first, four payments will be made to a membership year
-- and another for another membership year
-- then an attempt will be made to update the sole payment in a different year to be transferred to the year with already 4 membership payments
CREATE PROCEDURE test_payment_max_installments_update()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_PaymentID INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_TestStarted BOOLEAN DEFAULT FALSE;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        IF v_TestStarted = TRUE AND
           v_ErrorMessage = 'A maximum of 4 installments per membership year is allowed'
        THEN
            SELECT 'PASS' AS Result, v_ErrorMessage AS Message;
        ELSE
            SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
        END IF;
    END;

    START TRANSACTION;

    -- Create postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea
        WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Find an unused SSN.
    WHILE EXISTS (
        SELECT 1 FROM Person WHERE SSN = v_SSN
    ) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    -- Create a new person.
    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES
        ('Test', 'Payment', '1990-01-01', v_SSN,
         '5140000001', 'payment.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a club member.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PersonID, '2026-01-01', 'Male');

    SET v_MemberNo = LAST_INSERT_ID();

    -- Insert four valid installments for 2026.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, '2026-01-01', 2026, 40.00, 'Cash'),
        (v_MemberNo, '2026-02-01', 2026, 40.00, 'Cash'),
        (v_MemberNo, '2026-03-01', 2026, 40.00, 'Debit'),
        (v_MemberNo, '2026-04-01', 2026, 40.00, 'Credit');

    -- Insert a payment for membership year 2027.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, '2026-10-01', 2027, 40.00, 'Cash');

    SET v_PaymentID = LAST_INSERT_ID();

    -- TEST: Move the fifth payment to membership year 2026.
    SET v_TestStarted = TRUE;

    UPDATE Payment
    SET MembershipYear = 2026
    WHERE PaymentID = v_PaymentID;

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'A fifth installment was accepted through UPDATE' AS Message;

END$$

DELIMITER ;

CALL test_payment_max_installments_update();

DROP PROCEDURE IF EXISTS test_payment_max_installments_update;


