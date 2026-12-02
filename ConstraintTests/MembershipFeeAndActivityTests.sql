-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_membership_fee_age_transition;
-- this test makes sure, membership is properly calculated for members with different ages.
-- This tests makes sure, for minors, a membership fee of 100 is calculated and on the other hand a membership fee of 200 is calculated for major members
-- There is an interesting case, what to do for a member in the year they turn 17. We have decided to charge major membership fees when they turn 18 in that calender year.
-- this is our personal design choice. This isn't specified in the main project
DELIMITER $$
-- test to make sure, membership fee for a member is calculated properly
-- this is important because this will be used to decide what fees to make and are they active or not
-- important note, members start paying major member fees when they are 18 in that calender year, its a design choice
CREATE PROCEDURE test_membership_fee_age_transition()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;

    DECLARE v_Fee2024 DECIMAL(8,2);
    DECLARE v_Fee2025 DECIMAL(8,2);
    DECLARE v_Fee2026 DECIMAL(8,2);
    DECLARE v_Fee2027 DECIMAL(8,2);

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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
        ('Test', 'MembershipFee', '2008-12-31', v_SSN,
         '5140000001', 'fee.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the club member.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PersonID, '2024-01-01', 'Male');

    SET v_MemberNo = LAST_INSERT_ID();

    -- TEST: Calculate membership fees for different years.
    SET v_Fee2024 = GetRequiredMembershipFee(v_MemberNo, 2024);
    SET v_Fee2025 = GetRequiredMembershipFee(v_MemberNo, 2025);
    SET v_Fee2026 = GetRequiredMembershipFee(v_MemberNo, 2026);
    SET v_Fee2027 = GetRequiredMembershipFee(v_MemberNo, 2027);

    -- Display the actual and expected results.
    SELECT
        2024 AS MembershipYear,
        100.00 AS ExpectedFee,
        v_Fee2024 AS ActualFee,
        IF(v_Fee2024 = 100, 'PASS', 'FAIL') AS Result

    UNION ALL

    SELECT
        2025, 100.00, v_Fee2025,
        IF(v_Fee2025 = 100, 'PASS', 'FAIL')

    UNION ALL

    SELECT
        2026, 200.00, v_Fee2026,
        IF(v_Fee2026 = 200, 'PASS', 'FAIL')

    UNION ALL

    SELECT
        2027, 200.00, v_Fee2027,
        IF(v_Fee2027 = 200, 'PASS', 'FAIL');

    ROLLBACK;

END$$
DELIMITER ;
CALL test_membership_fee_age_transition();
DROP PROCEDURE IF EXISTS test_membership_fee_age_transition;
-- ==========================================================================================================================================================================

-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_first_year_member_status;
-- this test makes sure, when a club member is first registered, they remain inactive until they have fully paid their membership fees for that year.
DELIMITER $$
-- testing to make sure the business logic, that new registered members only become active once they have paid all their fees
-- unlike members who have been registered for longer. This is a design choice
CREATE PROCEDURE test_first_year_member_status()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Year INT DEFAULT YEAR(CURDATE());

    DECLARE v_Status1 BOOLEAN;
    DECLARE v_Status2 BOOLEAN;
    DECLARE v_Status3 BOOLEAN;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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
        ('Test', 'FirstYearMember', '1990-01-01', v_SSN,
         '5140000001', 'membership.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the member today.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PersonID, CURDATE(), 'Male');

    SET v_MemberNo = LAST_INSERT_ID();

    -- TEST 1: No payments.
    SET v_Status1 = IsMemberActive(v_MemberNo, CURDATE());

    -- Make a partial payment.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, CURDATE(), v_Year, 199.99, 'Cash');

    -- TEST 2: Membership fee is not fully paid.
    SET v_Status2 = IsMemberActive(v_MemberNo, CURDATE());

    -- Pay the remaining amount.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, CURDATE(), v_Year, 0.01, 'Cash');

    -- TEST 3: Membership fee is fully paid.
    SET v_Status3 = IsMemberActive(v_MemberNo, CURDATE());

    -- Display results.
    SELECT
        'No payment' AS Scenario,
        0.00 AS TotalPaid,
        0 AS ExpectedStatus,
        v_Status1 AS ActualStatus,
        IF(v_Status1 = 0, 'PASS', 'FAIL') AS Result

    UNION ALL

    SELECT
        'Partial payment', 199.99, 0, v_Status2,
        IF(v_Status2 = 0, 'PASS', 'FAIL')

    UNION ALL

    SELECT
        'Full payment', 200.00, 1, v_Status3,
        IF(v_Status3 = 1, 'PASS', 'FAIL');

    ROLLBACK;

END$$
DELIMITER ;
CALL test_first_year_member_status();
DROP PROCEDURE IF EXISTS test_first_year_member_status;
-- ==========================================================================================================================================================================

-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_existing_member_status;
-- this test makes sure, member's activity status is properly calculated.
-- regardless of their payment in the current year, they must pay the fees for the previous year to be active.
DELIMITER $$
-- tests to see if member active status is enforced properly or not
-- for a member to be active, they shuold have paid the previous years fees
-- if a member in year 2026 regardless if they have paid for 2026, if they have not paid for 2025, they are not actvie
CREATE PROCEDURE test_existing_member_status()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Year INT DEFAULT YEAR(CURDATE());

    DECLARE v_Status1 BOOLEAN;
    DECLARE v_Status2 BOOLEAN;
    DECLARE v_Status3 BOOLEAN;
    DECLARE v_Status4 BOOLEAN;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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
        ('Test', 'ExistingMember', '1990-01-01', v_SSN,
         '5140000001', 'membership.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the member three years ago.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (
        v_PersonID,
        MAKEDATE(v_Year - 3, 1),
        'Male'
    );

    SET v_MemberNo = LAST_INSERT_ID();

    -- TEST 1: No payments.
    SET v_Status1 = IsMemberActive(v_MemberNo, CURDATE());

    -- Fully pay the current year's membership fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, CURDATE(), v_Year, 200.00, 'Cash');

    -- TEST 2: Current year paid, previous year unpaid.
    SET v_Status2 = IsMemberActive(v_MemberNo, CURDATE());

    -- Partially pay the previous year's membership fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, CURDATE(), v_Year - 1, 199.99, 'Cash');

    -- TEST 3: Previous year's fee partially paid.
    SET v_Status3 = IsMemberActive(v_MemberNo, CURDATE());

    -- Pay the remaining previous year's fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, CURDATE(), v_Year - 1, 0.01, 'Cash');

    -- TEST 4: Previous year's fee fully paid.
    SET v_Status4 = IsMemberActive(v_MemberNo, CURDATE());

    -- Display results.
    SELECT
        'No payments' AS Scenario,
        0 AS ExpectedStatus,
        v_Status1 AS ActualStatus,
        IF(v_Status1 = 0, 'PASS', 'FAIL') AS Result

    UNION ALL

    SELECT
        'Current year fully paid', 0, v_Status2,
        IF(v_Status2 = 0, 'PASS', 'FAIL')

    UNION ALL

    SELECT
        'Previous year partially paid', 0, v_Status3,
        IF(v_Status3 = 0, 'PASS', 'FAIL')

    UNION ALL

    SELECT
        'Previous year fully paid', 1, v_Status4,
        IF(v_Status4 = 1, 'PASS', 'FAIL');

    ROLLBACK;

END$$
DELIMITER ;
CALL test_existing_member_status();
DROP PROCEDURE IF EXISTS test_existing_member_status;
-- ==========================================================================================================================================================================

-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_active_without_current_payment;
-- test to make sure, for current year if no payment is paid, if they paid for last year they should be active
-- this test registers a club member, 3 years ago than current year
-- pays for membership fee, for the last year
-- they should be active for current year
DELIMITER $$
CREATE PROCEDURE test_active_without_current_payment()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Year INT DEFAULT YEAR(CURDATE());
    DECLARE v_Status BOOLEAN;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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
        ('Test', 'ExistingMember', '1990-01-01', v_SSN,
         '5140000001', 'membership.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the member three years ago.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (
        v_PersonID,
        MAKEDATE(v_Year - 3, 1),
        'Male'
    );

    SET v_MemberNo = LAST_INSERT_ID();

    -- Fully pay only the previous year's membership fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, MAKEDATE(v_Year - 1, 1),
         v_Year - 1, 200.00, 'Cash');

    -- TEST: Check current membership status.
    SET v_Status = IsMemberActive(v_MemberNo, CURDATE());

    SELECT
        1 AS ExpectedStatus,
        v_Status AS ActualStatus,
        IF(v_Status = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;

END$$
DELIMITER ;
CALL test_active_without_current_payment();
DROP PROCEDURE IF EXISTS test_active_without_current_payment;
-- ==========================================================================================================================================================================

-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_active_age_transition;
-- tests to make sure, that when a minor member transitions from 17 to 18, they only need to pay 100 in fees for the previous year and they shuold still be active
-- this test is making sure the system performs in edge cases
-- in this test, a person with DOB cur_year - 18 (in the current year they qualify for major membership fee ) is registered 3 years ago.
-- to be active in the current year, they only need to pay 100 dollars, (minor membership fees)
DELIMITER $$
CREATE PROCEDURE test_active_age_transition()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Year INT DEFAULT YEAR(CURDATE());
    DECLARE v_Status BOOLEAN;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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

    -- Create a person who turns 18 this year.
    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES
        ('Test', 'AgeTransition', MAKEDATE(v_Year - 18, 1),
         v_SSN, '5140000001', 'membership.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the member three years ago.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (
        v_PersonID,
        MAKEDATE(v_Year - 3, 1),
        'Male'
    );

    SET v_MemberNo = LAST_INSERT_ID();

    -- Fully pay the previous year's minor membership fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, MAKEDATE(v_Year - 1, 1),
         v_Year - 1, 100.00, 'Cash');

    -- TEST: Check active status after becoming subject
    -- to major membership fees.
    SET v_Status = IsMemberActive(v_MemberNo, CURDATE());

    SELECT
        1 AS ExpectedStatus,
        v_Status AS ActualStatus,
        IF(v_Status = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;

END$$
DELIMITER ;
CALL test_active_age_transition();
DROP PROCEDURE IF EXISTS test_active_age_transition;
-- ==========================================================================================================================================================================

-- ==========================================================================================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_member_overpayment;
-- This test makes sure paying over the fees in a membership year doesn't carry over to the next year
-- this test pays 450 for year x-1, however, the excess doesn't carry over to year x
DELIMITER $$
CREATE PROCEDURE test_member_overpayment()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Year INT DEFAULT YEAR(CURDATE());

    DECLARE v_CurrentStatus BOOLEAN;
    DECLARE v_NextYearStatus BOOLEAN;

    -- Catch exceptions and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        SELECT 'FAIL' AS Result,
               v_ErrorMessage AS Message;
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
        ('Test', 'Overpayment', '1990-01-01', v_SSN,
         '5140000001', 'membership.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the member three years ago.
    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (
        v_PersonID,
        MAKEDATE(v_Year - 3, 1),
        'Male'
    );

    SET v_MemberNo = LAST_INSERT_ID();

    -- Overpay the previous year's membership fee.
    INSERT INTO Payment
        (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES
        (v_MemberNo, MAKEDATE(v_Year - 1, 1),
         v_Year - 1, 450.00, 'Cash');

    -- TEST 1: Current year status.
    SET v_CurrentStatus = IsMemberActive(
        v_MemberNo, CURDATE()
    );

    -- TEST 2: Next year status.
    SET v_NextYearStatus = IsMemberActive(
        v_MemberNo, MAKEDATE(v_Year + 1, 1)
    );

    -- Display results.
    SELECT
        'Current year status' AS Scenario,
        1 AS ExpectedStatus,
        v_CurrentStatus AS ActualStatus,
        IF(v_CurrentStatus = 1, 'PASS', 'FAIL') AS Result

    UNION ALL

    SELECT
        'Next year status', 0, v_NextYearStatus,
        IF(v_NextYearStatus = 0, 'PASS', 'FAIL');

    ROLLBACK;

END$$
DELIMITER ;
CALL test_member_overpayment();
DROP PROCEDURE IF EXISTS test_member_overpayment;
-- ==========================================================================================================================================================================

