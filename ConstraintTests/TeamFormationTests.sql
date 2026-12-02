-- ==============================================================================================================
-- Test 2.1: Create a formation with a valid Coach.
-- Expected: Formation is inserted.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_insert_coach;
DELIMITER $$
CREATE PROCEDURE test_tf_insert_coach()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.1' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    -- TEST: Perform the valid operation.
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation
    WHERE TeamID = v_Team1 AND SessionID = v_Session1 AND HeadCoachID = v_Coach1;

    SELECT 'Test 2.1' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_insert_coach();
DROP PROCEDURE IF EXISTS test_tf_insert_coach;

-- ==============================================================================================================
-- Test 2.2: Create a formation with an Assistant Coach instead of a Coach.
-- Expected: Insert is rejected; the session remains empty.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_insert_noncoach;
DELIMITER $$
CREATE PROCEDURE test_tf_insert_noncoach()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.2' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Assistant Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
        VALUES (v_Team1, v_Session1, v_Coach1);
    END;

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 0) INTO v_Actual
    FROM TeamFormation WHERE SessionID = v_Session1;

    SELECT 'Test 2.2' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'Head coach must have the Coach role' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'Head coach must have the Coach role'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_insert_noncoach();
DROP PROCEDURE IF EXISTS test_tf_insert_noncoach;

-- ==============================================================================================================
-- Test 2.3: Create two formations for teams from the same location.
-- Expected: Both formations exist in the session.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_two_same_locations;
DELIMITER $$
CREATE PROCEDURE test_tf_two_same_locations()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.3' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- TEST: Perform the valid operation.
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session1, v_Coach2);

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 2
            AND SUM(TeamID = v_Team1 AND HeadCoachID = v_Coach1) = 1
            AND SUM(TeamID = v_Team2 AND HeadCoachID = v_Coach2) = 1) INTO v_Actual
    FROM TeamFormation WHERE SessionID = v_Session1;

    SELECT 'Test 2.3' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_two_same_locations();
DROP PROCEDURE IF EXISTS test_tf_two_same_locations;

-- ==============================================================================================================
-- Test 2.4: Create two formations for teams from different locations.
-- Expected: Both formations exist in the session.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_two_different_locations;
DELIMITER $$
CREATE PROCEDURE test_tf_two_different_locations()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Location2 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.4' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 2 ', v_Tag), 'Branch',
            '200 Test Street', 'H9Z 9Z9', 50);
    SET v_Location2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location2);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location2, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- TEST: Perform the valid operation.
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session1, v_Coach2);

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 2
            AND SUM(TeamID = v_Team1 AND HeadCoachID = v_Coach1) = 1
            AND SUM(TeamID = v_Team2 AND HeadCoachID = v_Coach2) = 1) INTO v_Actual
    FROM TeamFormation WHERE SessionID = v_Session1;

    SELECT 'Test 2.4' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_two_different_locations();
DROP PROCEDURE IF EXISTS test_tf_two_different_locations;

-- ==============================================================================================================
-- Test 2.5: Insert a third distinct team into an already full session.
-- Expected: Insert is rejected; only the original two formations remain.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_third_formation;
DELIMITER $$
CREATE PROCEDURE test_tf_third_formation()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Team3 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Coach3 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_Formation2 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.5' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 3', v_Location1);
    SET v_Team3 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel3', '1990-01-01', v_SSN, '5140000003',
            CONCAT('formation.3.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach3 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach3, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach3, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session1, v_Coach2);
    SET v_Formation2 = LAST_INSERT_ID();

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
        VALUES (v_Team3, v_Session1, v_Coach3);
    END;

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 2
            AND SUM(FormationID = v_Formation1) = 1
            AND SUM(FormationID = v_Formation2) = 1) INTO v_Actual
    FROM TeamFormation WHERE SessionID = v_Session1;

    SELECT 'Test 2.5' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'A session cannot have more than two teams' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'A session cannot have more than two teams'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_third_formation();
DROP PROCEDURE IF EXISTS test_tf_third_formation;

-- ==============================================================================================================
-- Test 2.6: Replace the coach of a populated formation with another Coach.
-- Expected: Update succeeds; the existing player remains assigned.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_replace_coach;
DELIMITER $$
CREATE PROCEDURE test_tf_replace_coach()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_Fee DECIMAL(8,2);

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.6' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- Create an eligible adult player at the original team's location.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000009',
            CONCAT('formation.9.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_Location1, CURDATE());

    -- Initialize a missing fee row without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;
    SET v_Fee = GetRequiredMembershipFee(v_MemberNo, YEAR(CURDATE()));
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), v_Fee, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_Formation1, v_MemberNo, 'Point Guard');

    -- TEST: Perform the valid operation.
    UPDATE TeamFormation SET HeadCoachID = v_Coach2
    WHERE FormationID = v_Formation1;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1
      AND tf.TeamID = v_Team1 AND tf.SessionID = v_Session1
      AND tf.HeadCoachID = v_Coach2
      AND EXISTS (SELECT 1 FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID
                    AND pa.MemberNo = v_MemberNo AND pa.Position = 'Point Guard');

    SELECT 'Test 2.6' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_replace_coach();
DROP PROCEDURE IF EXISTS test_tf_replace_coach;

-- ==============================================================================================================
-- Test 2.7: Replace a valid Coach with an Administrator.
-- Expected: Update is rejected; the original coach and player remain.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_replace_with_noncoach;
DELIMITER $$
CREATE PROCEDURE test_tf_replace_with_noncoach()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_Fee DECIMAL(8,2);

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.7' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Administrator', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- Create an eligible adult player at the original team's location.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000009',
            CONCAT('formation.9.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_Location1, CURDATE());

    -- Initialize a missing fee row without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;
    SET v_Fee = GetRequiredMembershipFee(v_MemberNo, YEAR(CURDATE()));
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), v_Fee, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_Formation1, v_MemberNo, 'Point Guard');

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        UPDATE TeamFormation SET HeadCoachID = v_Coach2
        WHERE FormationID = v_Formation1;
    END;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1
      AND tf.TeamID = v_Team1 AND tf.SessionID = v_Session1
      AND tf.HeadCoachID = v_Coach1
      AND EXISTS (SELECT 1 FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID
                    AND pa.MemberNo = v_MemberNo AND pa.Position = 'Point Guard');

    SELECT 'Test 2.7' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'Head coach must have the Coach role' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'Head coach must have the Coach role'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_replace_with_noncoach();
DROP PROCEDURE IF EXISTS test_tf_replace_with_noncoach;

-- ==============================================================================================================
-- Test 2.8: Move an empty formation into a session with two other teams.
-- Expected: Update is rejected; all three formations retain their sessions.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_move_to_full_session;
DELIMITER $$
CREATE PROCEDURE test_tf_move_to_full_session()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Team3 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Session2 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Coach3 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_Formation2 INT;
    DECLARE v_Formation3 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.8' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 3', v_Location1);
    SET v_Team3 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '14:00:00', 'Training', '100 Test Street');
    SET v_Session2 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel3', '1990-01-01', v_SSN, '5140000003',
            CONCAT('formation.3.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach3 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach3, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach3, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session2, v_Coach2);
    SET v_Formation2 = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team3, v_Session2, v_Coach3);
    SET v_Formation3 = LAST_INSERT_ID();

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        UPDATE TeamFormation SET SessionID = v_Session2
        WHERE FormationID = v_Formation1;
    END;

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 3
            AND SUM(FormationID = v_Formation1 AND SessionID = v_Session1) = 1
            AND SUM(FormationID = v_Formation2 AND SessionID = v_Session2) = 1
            AND SUM(FormationID = v_Formation3 AND SessionID = v_Session2) = 1) INTO v_Actual
    FROM TeamFormation WHERE SessionID IN (v_Session1, v_Session2);

    SELECT 'Test 2.8' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'A session cannot have more than two teams' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'A session cannot have more than two teams'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_move_to_full_session();
DROP PROCEDURE IF EXISTS test_tf_move_to_full_session;

-- ==============================================================================================================
-- Test 2.9: Change the team of a populated formation (same location, to isolate the rule).
-- Expected: Update is rejected; original team and assignment remain.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_change_populated_team;
DELIMITER $$
CREATE PROCEDURE test_tf_change_populated_team()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_Fee DECIMAL(8,2);

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.9' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- Create an eligible adult player at the original team's location.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000009',
            CONCAT('formation.9.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_Location1, CURDATE());

    -- Initialize a missing fee row without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;
    SET v_Fee = GetRequiredMembershipFee(v_MemberNo, YEAR(CURDATE()));
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), v_Fee, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_Formation1, v_MemberNo, 'Point Guard');

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        UPDATE TeamFormation SET TeamID = v_Team2
        WHERE FormationID = v_Formation1;
    END;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1
      AND tf.TeamID = v_Team1 AND tf.SessionID = v_Session1
      AND tf.HeadCoachID = v_Coach1
      AND EXISTS (SELECT 1 FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID
                    AND pa.MemberNo = v_MemberNo AND pa.Position = 'Point Guard');

    SELECT 'Test 2.9' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'Remove player assignments before changing team or session' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'Remove player assignments before changing team or session'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_change_populated_team();
DROP PROCEDURE IF EXISTS test_tf_change_populated_team;

-- ==============================================================================================================
-- Test 2.10: Move a populated formation to an otherwise empty session four hours later.
-- Expected: Update is rejected; original session and assignment remain.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_change_populated_session;
DELIMITER $$
CREATE PROCEDURE test_tf_change_populated_session()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Session2 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_Fee DECIMAL(8,2);

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.10' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '14:00:00', 'Training', '100 Test Street');
    SET v_Session2 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- Create an eligible adult player at the original team's location.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000009',
            CONCAT('formation.9.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_Location1, CURDATE());

    -- Initialize a missing fee row without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;
    SET v_Fee = GetRequiredMembershipFee(v_MemberNo, YEAR(CURDATE()));
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), v_Fee, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_Formation1, v_MemberNo, 'Point Guard');

    -- TEST: Only the operation under test may be rejected.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        UPDATE TeamFormation SET SessionID = v_Session2
        WHERE FormationID = v_Formation1;
    END;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1
      AND tf.TeamID = v_Team1 AND tf.SessionID = v_Session1
      AND tf.HeadCoachID = v_Coach1
      AND EXISTS (SELECT 1 FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID
                    AND pa.MemberNo = v_MemberNo AND pa.Position = 'Point Guard');

    SELECT 'Test 2.10' AS Test,
           'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_Actual AS MatchingStateCount,
           'Remove player assignments before changing team or session' AS ExpectedMessage,
           v_ErrorMessage AS ActualMessage,
           IF(v_Rejected AND v_ErrorMessage = 'Remove player assignments before changing team or session'
              AND v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_change_populated_session();
DROP PROCEDURE IF EXISTS test_tf_change_populated_session;

-- ==============================================================================================================
-- Test 2.11a: Change the team of an empty formation.
-- Expected: Update succeeds; the new team is stored.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_change_empty_team;
DELIMITER $$
CREATE PROCEDURE test_tf_change_empty_team()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Formation1 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.11a' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    -- TEST: Perform the valid operation.
    UPDATE TeamFormation SET TeamID = v_Team2
    WHERE FormationID = v_Formation1;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1
      AND tf.TeamID = v_Team2 AND tf.SessionID = v_Session1
      AND tf.HeadCoachID = v_Coach1;

    SELECT 'Test 2.11a' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_change_empty_team();
DROP PROCEDURE IF EXISTS test_tf_change_empty_team;

-- ==============================================================================================================
-- Test 2.11b: Move an empty formation to a session with one other team.
-- Expected: Update succeeds and the destination now contains exactly two formations.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_change_empty_session;
DELIMITER $$
CREATE PROCEDURE test_tf_change_empty_session()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Session2 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_Formation2 INT;

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.11b' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '14:00:00', 'Training', '100 Test Street');
    SET v_Session2 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session2, v_Coach2);
    SET v_Formation2 = LAST_INSERT_ID();

    -- TEST: Perform the valid operation.
    UPDATE TeamFormation SET SessionID = v_Session2
    WHERE FormationID = v_Formation1;

    -- Verify the resulting database state.
    SELECT (COUNT(*) = 2
            AND SUM(FormationID = v_Formation1 AND TeamID = v_Team1 AND HeadCoachID = v_Coach1) = 1
            AND SUM(FormationID = v_Formation2 AND TeamID = v_Team2 AND HeadCoachID = v_Coach2) = 1) INTO v_Actual
    FROM TeamFormation WHERE SessionID = v_Session2;

    SELECT 'Test 2.11b' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_change_empty_session();
DROP PROCEDURE IF EXISTS test_tf_change_empty_session;

-- ==============================================================================================================
-- Test 2.12: Update a score in a session that already contains two formations.
-- Expected: Update succeeds; both formations and the existing player remain.
USE upc353_2;
DROP PROCEDURE IF EXISTS test_tf_score_full_session;
DELIMITER $$
CREATE PROCEDURE test_tf_score_full_session()
BEGIN
    DECLARE v_Tag CHAR(36) DEFAULT (UUID());
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_Actual INT DEFAULT 0;
    DECLARE v_Location1 INT;
    DECLARE v_Team1 INT;
    DECLARE v_Team2 INT;
    DECLARE v_Session1 INT;
    DECLARE v_Coach1 INT;
    DECLARE v_Coach2 INT;
    DECLARE v_Formation1 INT;
    DECLARE v_Formation2 INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_Fee DECIMAL(8,2);

    -- Unexpected setup or execution errors must fail the test and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'Test 2.12' AS Test, 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create a postal area only if needed.
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Formation Test 1 ', v_Tag), 'Branch',
            '100 Test Street', 'H9Z 9Z9', 50);
    SET v_Location1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 1', v_Location1);
    SET v_Team1 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team 2', v_Location1);
    SET v_Team2 = LAST_INSERT_ID();

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '100 Test Street');
    SET v_Session1 = LAST_INSERT_ID();

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel1', '1990-01-01', v_SSN, '5140000001',
            CONCAT('formation.1.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach1 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach1, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach1, v_Location1, 'Other', CURDATE());

    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Personnel2', '1990-01-01', v_SSN, '5140000002',
            CONCAT('formation.2.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_Coach2 = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_Coach2, 'Coach', 'Volunteer');
    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_Coach2, v_Location1, 'Other', CURDATE());

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team1, v_Session1, v_Coach1);
    SET v_Formation1 = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_Team2, v_Session1, v_Coach2);
    SET v_Formation2 = LAST_INSERT_ID();

    -- Create an eligible adult player at the original team's location.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000009',
            CONCAT('formation.9.', v_Tag, '@example.com'), '100 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_Location1, CURDATE());

    -- Initialize a missing fee row without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;
    SET v_Fee = GetRequiredMembershipFee(v_MemberNo, YEAR(CURDATE()));
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), v_Fee, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_Formation1, v_MemberNo, 'Point Guard');

    -- TEST: Perform the valid operation.
    UPDATE TeamFormation SET Score = 42
    WHERE FormationID = v_Formation1;

    -- Verify the resulting database state.
    SELECT COUNT(*) INTO v_Actual
    FROM TeamFormation tf
    WHERE tf.FormationID = v_Formation1 AND tf.TeamID = v_Team1
      AND tf.SessionID = v_Session1 AND tf.HeadCoachID = v_Coach1 AND tf.Score = 42
      AND EXISTS (SELECT 1 FROM TeamFormation tf2
                  WHERE tf2.FormationID = v_Formation2 AND tf2.SessionID = v_Session1)
      AND EXISTS (SELECT 1 FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID AND pa.MemberNo = v_MemberNo
                    AND pa.Position = 'Point Guard');

    SELECT 'Test 2.12' AS Test,
           'Accepted' AS Expected,
           'Accepted' AS Actual,
           1 AS ExpectedMatchingStateCount,
           v_Actual AS ActualMatchingStateCount,
           IF(v_Actual = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_tf_score_full_session();
DROP PROCEDURE IF EXISTS test_tf_score_full_session;
-- ==============================================================================================================
