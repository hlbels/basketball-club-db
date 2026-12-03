-- ==============================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_team_location_change_without_players;
-- Test 1.1: A team with no assigned players can change its location.
-- Expected: The update succeeds and the team references the new location.
DELIMITER $$
CREATE PROCEDURE test_team_location_change_without_players()
BEGIN
    DECLARE v_LocationID1 INT;
    DECLARE v_LocationID2 INT;
    DECLARE v_TeamID INT;
    DECLARE v_TestTag CHAR(36) DEFAULT (UUID());
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_ActualLocationID INT;

    -- Catch unexpected errors and roll back all test data.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create the postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Create two independent branch locations with unique names.
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test A ', v_TestTag), 'Branch',
            '300 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID1 = LAST_INSERT_ID();

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test B ', v_TestTag), 'Branch',
            '400 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team', v_LocationID1);
    SET v_TeamID = LAST_INSERT_ID();

    -- TEST: Change the location before any players have been assigned.
    UPDATE Team SET LocationID = v_LocationID2
    WHERE TeamID = v_TeamID;

    SELECT LocationID INTO v_ActualLocationID
    FROM Team WHERE TeamID = v_TeamID;

    SELECT v_LocationID2 AS ExpectedLocationID,
           v_ActualLocationID AS ActualLocationID,
           IF(v_ActualLocationID = v_LocationID2, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_team_location_change_without_players();
DROP PROCEDURE IF EXISTS test_team_location_change_without_players;
-- ==============================================================================================================

-- ==============================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_team_location_change_with_players;
-- Test 1.2: A team's location cannot be changed if the change would invalidate
-- an existing player assignment. The player belongs only to the original location.
-- Expected: The update is rejected and the team retains its original location.
-- Current implementation has no Team UPDATE trigger, so this test should FAIL.
DELIMITER $$
CREATE PROCEDURE test_team_location_change_with_players()
BEGIN
    DECLARE v_LocationID1 INT;
    DECLARE v_LocationID2 INT;
    DECLARE v_TeamID INT;
    DECLARE v_TestTag CHAR(36) DEFAULT (UUID());
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_CoachID INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SessionID INT;
    DECLARE v_FormationID INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ActualLocationID INT;
    DECLARE v_Rejected BOOLEAN DEFAULT FALSE;

    -- Catch unexpected errors and roll back all test data.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create the postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Create two independent branch locations with unique names.
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test A ', v_TestTag), 'Branch',
            '300 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID1 = LAST_INSERT_ID();

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test B ', v_TestTag), 'Branch',
            '400 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team', v_LocationID1);
    SET v_TeamID = LAST_INSERT_ID();

    -- Find an unused SSN and create a coach.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Coach', '1985-01-01', v_SSN, '5140000001',
            'coach.test@example.com', '300 Test Street', 'H9Z 9Z9');
    SET v_CoachID = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_CoachID, 'Coach', 'Volunteer');

    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_CoachID, v_LocationID1, 'Other', CURDATE());

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '300 Test Street');
    SET v_SessionID = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_TeamID, v_SessionID, v_CoachID);
    SET v_FormationID = LAST_INSERT_ID();

    -- Create an adult member with a separate unused SSN.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000002',
            'player.test@example.com', '300 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_LocationID1, CURDATE());

    -- Ensure the standard adult fee exists without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;

    -- Pay the first year's fee to make the player financially eligible.
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_FormationID, v_MemberNo, 'Point Guard');

    -- TEST: Attempt to move the team to a location where its player does not belong.
    -- Catch only a business-rule rejection here; setup errors remain failures.
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1
                v_ErrorMessage = MESSAGE_TEXT;
            SET v_Rejected = TRUE;
        END;

        UPDATE Team SET LocationID = v_LocationID2
        WHERE TeamID = v_TeamID;
    END;

    SELECT LocationID INTO v_ActualLocationID
    FROM Team WHERE TeamID = v_TeamID;

    SELECT 'Rejected' AS Expected,
           IF(v_Rejected, 'Rejected', 'Accepted') AS Actual,
           v_LocationID1 AS ExpectedLocationID,
           v_ActualLocationID AS ActualLocationID,
           v_ErrorMessage AS Message,
           IF(v_Rejected AND v_ActualLocationID = v_LocationID1,
              'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_team_location_change_with_players();
DROP PROCEDURE IF EXISTS test_team_location_change_with_players;
-- ==============================================================================================================

-- ==============================================================================================================
USE upc353_2;
DROP PROCEDURE IF EXISTS test_team_name_change_with_players;
-- Test 1.3: Changing a team's name must not invalidate its existing formation
-- or player assignment.
-- Expected: The new name is stored and the original formation, player and
-- location remain unchanged.
DELIMITER $$
CREATE PROCEDURE test_team_name_change_with_players()
BEGIN
    DECLARE v_LocationID1 INT;
    DECLARE v_LocationID2 INT;
    DECLARE v_TeamID INT;
    DECLARE v_TestTag CHAR(36) DEFAULT (UUID());
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_CoachID INT;
    DECLARE v_PlayerPersonID INT;
    DECLARE v_MemberNo INT;
    DECLARE v_SessionID INT;
    DECLARE v_FormationID INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ActualName VARCHAR(80);
    DECLARE v_ActualLocationID INT;
    DECLARE v_AssignmentCount INT;

    -- Catch unexpected errors and roll back all test data.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
    END;

    START TRANSACTION;

    -- Create the postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Create two independent branch locations with unique names.
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test A ', v_TestTag), 'Branch',
            '300 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID1 = LAST_INSERT_ID();

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('Team Test B ', v_TestTag), 'Branch',
            '400 Test Street', 'H9Z 9Z9', 50);
    SET v_LocationID2 = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID)
    VALUES ('Test Team', v_LocationID1);
    SET v_TeamID = LAST_INSERT_ID();

    -- Find an unused SSN and create a coach.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Coach', '1985-01-01', v_SSN, '5140000001',
            'coach.test@example.com', '300 Test Street', 'H9Z 9Z9');
    SET v_CoachID = LAST_INSERT_ID();

    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_CoachID, 'Coach', 'Volunteer');

    INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
    VALUES (v_CoachID, v_LocationID1, 'Other', CURDATE());

    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (CURDATE(), '10:00:00', 'Training', '300 Test Street');
    SET v_SessionID = LAST_INSERT_ID();

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (v_TeamID, v_SessionID, v_CoachID);
    SET v_FormationID = LAST_INSERT_ID();

    -- Create an adult member with a separate unused SSN.
    WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES ('Test', 'Player', '1990-01-01', v_SSN, '5140000002',
            'player.test@example.com', '300 Test Street', 'H9Z 9Z9');
    SET v_PlayerPersonID = LAST_INSERT_ID();

    INSERT INTO ClubMember (PersonID, DateJoined, Gender)
    VALUES (v_PlayerPersonID, CURDATE(), 'Male');
    SET v_MemberNo = LAST_INSERT_ID();

    INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
    VALUES (v_MemberNo, v_LocationID1, CURDATE());

    -- Ensure the standard adult fee exists without modifying existing fee records.
    IF NOT EXISTS (SELECT 1 FROM MembershipFee WHERE Category = 'Major') THEN
        INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
        VALUES ('Major', 18, 9999, 200.00);
    END IF;

    -- Pay the first year's fee to make the player financially eligible.
    INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
    VALUES (v_MemberNo, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
    VALUES (v_FormationID, v_MemberNo, 'Point Guard');

    -- TEST: Rename a team that already has an assigned player.
    UPDATE Team SET TeamName = 'Renamed Test Team'
    WHERE TeamID = v_TeamID;

    SELECT TeamName, LocationID INTO v_ActualName, v_ActualLocationID
    FROM Team WHERE TeamID = v_TeamID;

    -- Verify that the original formation and player assignment still exist.
    SELECT COUNT(*) INTO v_AssignmentCount
    FROM TeamFormation tf
    JOIN PlayerAssignment pa ON pa.FormationID = tf.FormationID
    WHERE tf.FormationID = v_FormationID
      AND tf.TeamID = v_TeamID
      AND tf.SessionID = v_SessionID
      AND tf.HeadCoachID = v_CoachID
      AND pa.MemberNo = v_MemberNo
      AND pa.Position = 'Point Guard';

    SELECT 'Renamed Test Team' AS ExpectedName,
           v_ActualName AS ActualName,
           v_LocationID1 AS ExpectedLocationID,
           v_ActualLocationID AS ActualLocationID,
           1 AS ExpectedAssignmentCount,
           v_AssignmentCount AS ActualAssignmentCount,
           IF(v_ActualName = 'Renamed Test Team'
              AND v_ActualLocationID = v_LocationID1
              AND v_AssignmentCount = 1, 'PASS', 'FAIL') AS Result;

    ROLLBACK;
END$$
DELIMITER ;
CALL test_team_name_change_with_players();
DROP PROCEDURE IF EXISTS test_team_name_change_with_players;
-- ==============================================================================================================

