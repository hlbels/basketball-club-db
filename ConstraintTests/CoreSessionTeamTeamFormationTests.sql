USE upc353_2;

-- ============================================================================
-- Test 1: valid coaches, same/different locations, maximum two formations.
DROP PROCEDURE IF EXISTS test_key_formation_rules;
DELIMITER $$
CREATE PROCEDURE test_key_formation_rules()
BEGIN
    DECLARE tag CHAR(36) DEFAULT (UUID());
    DECLARE ssn_value CHAR(11) DEFAULT '99900000001';
    DECLARE err TEXT;
    DECLARE rejected BOOLEAN;
    DECLARE i INT DEFAULT 1;
    DECLARE person_id INT;
    DECLARE member_id INT;
    DECLARE coach_a INT;
    DECLARE coach_b INT;
    DECLARE loc_a INT;
    DECLARE loc_b INT;
    DECLARE team_a INT;
    DECLARE team_b INT;
    DECLARE team_c INT;
    DECLARE session_a INT;
    DECLARE session_b INT;
    DECLARE form_a INT;
    DECLARE form_b INT;
    DECLARE form_c INT;
    DECLARE start_at DATETIME;
    DECLARE session_day DATE;
    DECLARE m1 INT;
    DECLARE m2 INT;
    DECLARE m3 INT;
    DECLARE m4 INT;
    DECLARE position_name VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, err AS UnexpectedError;
    END;

    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 A ', tag), 'Branch', '100 Test Street', 'H9Z 9Z9', 100);
    SET loc_a = LAST_INSERT_ID();
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 B ', tag), 'Branch', '200 Test Street', 'H9Z 9Z9', 100);
    SET loc_b = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID) VALUES ('Test A', loc_a);
    SET team_a = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test B', loc_b);
    SET team_b = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test C', loc_a);
    SET team_c = LAST_INSERT_ID();

    -- Create two independent coaches.
    SET i = 1;
    WHILE i <= 2 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Coach', '1985-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-coach', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO Personnel (PersonID, Role, Mandate) VALUES (person_id, 'Coach', 'Volunteer');
        INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
        VALUES (person_id, IF(i = 1, loc_a, loc_b), 'Other', CURDATE());
        IF i = 1 THEN SET coach_a = person_id; ELSE SET coach_b = person_id; END IF;
        SET i = i + 1;
    END WHILE;

    -- Tomorrow avoids a past start time regardless of when the test runs.
    SET session_day = DATE_ADD(CURDATE(), INTERVAL 1 DAY);
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, '10:00:00', 'Game', '100 Test Street');
    SET session_a = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (team_a, session_a, coach_a);
    SET form_a = LAST_INSERT_ID();

    -- 1.0a Reject initial Completed status: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address, Status) VALUES (session_day, '11:00:00', 'Game', '100 Test Street', 'Completed');
    END;
    SELECT '1.0a Reject initial Completed status' AS Test,
           IF(rejected AND err = 'A new session must have Scheduled status', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 1.0b Reject past session: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address) VALUES (DATE_SUB(CURDATE(), INTERVAL 1 DAY), '10:00:00', 'Game', '100 Test Street');
    END;
    SELECT '1.0b Reject past session' AS Test,
           IF(rejected AND err = 'A session cannot be scheduled in the past', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID) VALUES (team_b, session_a, coach_b);
    SET form_b = LAST_INSERT_ID();
    SELECT '1a Two teams from different locations' AS Test, IF((SELECT COUNT(*) FROM TeamFormation WHERE SessionID = session_a) = 2, 'PASS', 'FAIL') AS Result;

    -- 1b Third formation: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID) VALUES (team_c, session_a, coach_a);
    END;
    SELECT '1b Third formation' AS Test,
           IF(rejected AND err = 'A session cannot have more than two teams', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    DELETE FROM TeamFormation WHERE FormationID = form_b;
    UPDATE Personnel SET Role = 'Assistant Coach' WHERE PersonID = coach_b;
    -- 1c Non-coach as head coach: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID) VALUES (team_c, session_a, coach_b);
    END;
    SELECT '1c Non-coach as head coach' AS Test,
           IF(rejected AND err = 'Head coach must have the Coach role', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID) VALUES (team_c, session_a, coach_a);
    SELECT '1d Two teams from same location' AS Test, IF((SELECT COUNT(*) FROM TeamFormation WHERE SessionID = session_a) = 2, 'PASS', 'FAIL') AS Result;


    ROLLBACK;
END$$
DELIMITER ;
CALL test_key_formation_rules();
DROP PROCEDURE IF EXISTS test_key_formation_rules;

-- ============================================================================
-- Test 2: valid assignment, wrong location, mixed gender, unpaid membership; update validation.
DROP PROCEDURE IF EXISTS test_key_player_eligibility;
DELIMITER $$
CREATE PROCEDURE test_key_player_eligibility()
BEGIN
    DECLARE tag CHAR(36) DEFAULT (UUID());
    DECLARE ssn_value CHAR(11) DEFAULT '99900000001';
    DECLARE err TEXT;
    DECLARE rejected BOOLEAN;
    DECLARE i INT DEFAULT 1;
    DECLARE person_id INT;
    DECLARE member_id INT;
    DECLARE coach_a INT;
    DECLARE coach_b INT;
    DECLARE loc_a INT;
    DECLARE loc_b INT;
    DECLARE team_a INT;
    DECLARE team_b INT;
    DECLARE team_c INT;
    DECLARE session_a INT;
    DECLARE session_b INT;
    DECLARE form_a INT;
    DECLARE form_b INT;
    DECLARE form_c INT;
    DECLARE start_at DATETIME;
    DECLARE session_day DATE;
    DECLARE m1 INT;
    DECLARE m2 INT;
    DECLARE m3 INT;
    DECLARE m4 INT;
    DECLARE position_name VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, err AS UnexpectedError;
    END;

    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 A ', tag), 'Branch', '100 Test Street', 'H9Z 9Z9', 100);
    SET loc_a = LAST_INSERT_ID();
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 B ', tag), 'Branch', '200 Test Street', 'H9Z 9Z9', 100);
    SET loc_b = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID) VALUES ('Test A', loc_a);
    SET team_a = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test B', loc_b);
    SET team_b = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test C', loc_a);
    SET team_c = LAST_INSERT_ID();

    -- Create two independent coaches.
    SET i = 1;
    WHILE i <= 2 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Coach', '1985-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-coach', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO Personnel (PersonID, Role, Mandate) VALUES (person_id, 'Coach', 'Volunteer');
        INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
        VALUES (person_id, IF(i = 1, loc_a, loc_b), 'Other', CURDATE());
        IF i = 1 THEN SET coach_a = person_id; ELSE SET coach_b = person_id; END IF;
        SET i = i + 1;
    END WHILE;

    -- Tomorrow avoids a past start time regardless of when the test runs.
    SET session_day = DATE_ADD(CURDATE(), INTERVAL 1 DAY);
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, '10:00:00', 'Game', '100 Test Street');
    SET session_a = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (team_a, session_a, coach_a);
    SET form_a = LAST_INSERT_ID();

    -- Create four players: valid, wrong location, opposite gender and unpaid.
    SET i = 1;
    WHILE i <= 4 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Player', '1990-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-player', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO ClubMember (PersonID, DateJoined, Gender)
        VALUES (person_id, CURDATE(), IF(i = 3, 'Female', 'Male'));
        SET member_id = LAST_INSERT_ID();
        INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
        VALUES (member_id, IF(i = 2, loc_b, loc_a), CURDATE());
        IF i <> 4 THEN
            INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
            VALUES (member_id, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');
            IF NOT IsMemberActive(member_id, session_day) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Test setup: paid player is not active';
            END IF;
        END IF;
        IF i = 1 THEN SET m1 = member_id;
        ELSEIF i = 2 THEN SET m2 = member_id;
        ELSEIF i = 3 THEN SET m3 = member_id;
        ELSEIF i = 4 THEN SET m4 = member_id;
        END IF;
        SET i = i + 1;
    END WHILE;

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m1, 'Point Guard');
    SELECT '2a Valid assignment' AS Test, IF(EXISTS (SELECT 1 FROM PlayerAssignment WHERE FormationID = form_a AND MemberNo = m1), 'PASS', 'FAIL') AS Result;

    -- 2b Wrong location: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m2, 'Center');
    END;
    SELECT '2b Wrong location' AS Test,
           IF(rejected AND err = 'Player must belong to the same location as the team', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 2c Mixed gender: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m3, 'Center');
    END;
    SELECT '2c Mixed gender' AS Test,
           IF(rejected AND err = 'All players in a formation must have the same gender', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 2d Unpaid player: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m4, 'Center');
    END;
    SELECT '2d Unpaid player' AS Test,
           IF(rejected AND err = 'Player is not active for the session date', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 2e Replace with wrong-location player: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE PlayerAssignment SET MemberNo = m2 WHERE FormationID = form_a AND MemberNo = m1;
    END;
    SELECT '2e Replace with wrong-location player' AS Test,
           IF(rejected AND err = 'Player must belong to the same location as the team', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    UPDATE PlayerAssignment SET Position = 'Center' WHERE FormationID = form_a AND MemberNo = m1;
    SELECT '2f Valid position update' AS Test, IF(EXISTS (SELECT 1 FROM PlayerAssignment WHERE FormationID = form_a AND MemberNo = m1 AND Position = 'Center'), 'PASS', 'FAIL') AS Result;


    ROLLBACK;
END$$
DELIMITER ;
CALL test_key_player_eligibility();
DROP PROCEDURE IF EXISTS test_key_player_eligibility;

-- ============================================================================
-- Test 3: same-day conflict, exactly three hours, session update conflict (project requirement 21).
DROP PROCEDURE IF EXISTS test_key_scheduling;
DELIMITER $$
CREATE PROCEDURE test_key_scheduling()
BEGIN
    DECLARE tag CHAR(36) DEFAULT (UUID());
    DECLARE ssn_value CHAR(11) DEFAULT '99900000001';
    DECLARE err TEXT;
    DECLARE rejected BOOLEAN;
    DECLARE i INT DEFAULT 1;
    DECLARE person_id INT;
    DECLARE member_id INT;
    DECLARE coach_a INT;
    DECLARE coach_b INT;
    DECLARE loc_a INT;
    DECLARE loc_b INT;
    DECLARE team_a INT;
    DECLARE team_b INT;
    DECLARE team_c INT;
    DECLARE session_a INT;
    DECLARE session_b INT;
    DECLARE form_a INT;
    DECLARE form_b INT;
    DECLARE form_c INT;
    DECLARE start_at DATETIME;
    DECLARE session_day DATE;
    DECLARE m1 INT;
    DECLARE m2 INT;
    DECLARE m3 INT;
    DECLARE m4 INT;
    DECLARE position_name VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, err AS UnexpectedError;
    END;

    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 A ', tag), 'Branch', '100 Test Street', 'H9Z 9Z9', 100);
    SET loc_a = LAST_INSERT_ID();
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 B ', tag), 'Branch', '200 Test Street', 'H9Z 9Z9', 100);
    SET loc_b = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID) VALUES ('Test A', loc_a);
    SET team_a = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test B', loc_b);
    SET team_b = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test C', loc_a);
    SET team_c = LAST_INSERT_ID();

    -- Create two independent coaches.
    SET i = 1;
    WHILE i <= 2 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Coach', '1985-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-coach', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO Personnel (PersonID, Role, Mandate) VALUES (person_id, 'Coach', 'Volunteer');
        INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
        VALUES (person_id, IF(i = 1, loc_a, loc_b), 'Other', CURDATE());
        IF i = 1 THEN SET coach_a = person_id; ELSE SET coach_b = person_id; END IF;
        SET i = i + 1;
    END WHILE;

    -- Tomorrow avoids a past start time regardless of when the test runs.
    SET session_day = DATE_ADD(CURDATE(), INTERVAL 1 DAY);
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, '10:00:00', 'Game', '100 Test Street');
    SET session_a = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (team_a, session_a, coach_a);
    SET form_a = LAST_INSERT_ID();

    -- Create four players: valid, wrong location, opposite gender and unpaid.
    SET i = 1;
    WHILE i <= 4 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Player', '1990-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-player', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO ClubMember (PersonID, DateJoined, Gender)
        VALUES (person_id, CURDATE(), IF(i = 3, 'Female', 'Male'));
        SET member_id = LAST_INSERT_ID();
        INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
        VALUES (member_id, IF(i = 2, loc_b, loc_a), CURDATE());
        IF i <> 4 THEN
            INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
            VALUES (member_id, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');
            IF NOT IsMemberActive(member_id, session_day) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Test setup: paid player is not active';
            END IF;
        END IF;
        IF i = 1 THEN SET m1 = member_id;
        ELSEIF i = 2 THEN SET m2 = member_id;
        ELSEIF i = 3 THEN SET m3 = member_id;
        ELSEIF i = 4 THEN SET m4 = member_id;
        END IF;
        SET i = i + 1;
    END WHILE;

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m1, 'Point Guard');
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, '12:59:59', 'Training', '100 Test Street');
    SET session_b = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID) VALUES (team_a, session_b, coach_a);
    SET form_b = LAST_INSERT_ID();
    UPDATE Session SET SessionStartTime = '10:00:00' WHERE SessionID = session_b;
    -- 3.0 Same start time: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_b, m1, 'Center');
    END;
    SELECT '3.0 Same start time' AS Test,
           IF(rejected AND err = 'Player has another session within three hours', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    UPDATE Session SET SessionStartTime = '12:59:59' WHERE SessionID = session_b;

    -- 3a Less than three hours: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_b, m1, 'Center');
    END;
    SELECT '3a Less than three hours' AS Test,
           IF(rejected AND err = 'Player has another session within three hours', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    UPDATE Session SET SessionStartTime = '13:00:00' WHERE SessionID = session_b;
    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_b, m1, 'Center');
    SELECT '3b Exactly three hours' AS Test, IF(EXISTS (SELECT 1 FROM PlayerAssignment WHERE FormationID = form_b AND MemberNo = m1), 'PASS', 'FAIL') AS Result;

    -- 3c Reschedule into conflict: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET SessionStartTime = '12:59:59' WHERE SessionID = session_b;
    END;
    SELECT '3c Reschedule into conflict' AS Test,
           IF(rejected AND err = 'Session causes a player scheduling conflict', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;


    ROLLBACK;
END$$
DELIMITER ;
CALL test_key_scheduling();
DROP PROCEDURE IF EXISTS test_key_scheduling;

-- ============================================================================
-- Test 4: team location lock, formation reassignment lock, scheduled session cascade.
DROP PROCEDURE IF EXISTS test_key_team_and_cascade;
DELIMITER $$
CREATE PROCEDURE test_key_team_and_cascade()
BEGIN
    DECLARE tag CHAR(36) DEFAULT (UUID());
    DECLARE ssn_value CHAR(11) DEFAULT '99900000001';
    DECLARE err TEXT;
    DECLARE rejected BOOLEAN;
    DECLARE i INT DEFAULT 1;
    DECLARE person_id INT;
    DECLARE member_id INT;
    DECLARE coach_a INT;
    DECLARE coach_b INT;
    DECLARE loc_a INT;
    DECLARE loc_b INT;
    DECLARE team_a INT;
    DECLARE team_b INT;
    DECLARE team_c INT;
    DECLARE session_a INT;
    DECLARE session_b INT;
    DECLARE form_a INT;
    DECLARE form_b INT;
    DECLARE form_c INT;
    DECLARE start_at DATETIME;
    DECLARE session_day DATE;
    DECLARE m1 INT;
    DECLARE m2 INT;
    DECLARE m3 INT;
    DECLARE m4 INT;
    DECLARE position_name VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, err AS UnexpectedError;
    END;

    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 A ', tag), 'Branch', '100 Test Street', 'H9Z 9Z9', 100);
    SET loc_a = LAST_INSERT_ID();
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 B ', tag), 'Branch', '200 Test Street', 'H9Z 9Z9', 100);
    SET loc_b = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID) VALUES ('Test A', loc_a);
    SET team_a = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test B', loc_b);
    SET team_b = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test C', loc_a);
    SET team_c = LAST_INSERT_ID();

    -- Create two independent coaches.
    SET i = 1;
    WHILE i <= 2 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Coach', '1985-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-coach', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO Personnel (PersonID, Role, Mandate) VALUES (person_id, 'Coach', 'Volunteer');
        INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
        VALUES (person_id, IF(i = 1, loc_a, loc_b), 'Other', CURDATE());
        IF i = 1 THEN SET coach_a = person_id; ELSE SET coach_b = person_id; END IF;
        SET i = i + 1;
    END WHILE;

    -- Tomorrow avoids a past start time regardless of when the test runs.
    SET session_day = DATE_ADD(CURDATE(), INTERVAL 1 DAY);
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, '10:00:00', 'Game', '100 Test Street');
    SET session_a = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (team_a, session_a, coach_a);
    SET form_a = LAST_INSERT_ID();

    -- Create four players: valid, wrong location, opposite gender and unpaid.
    SET i = 1;
    WHILE i <= 4 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Player', '1990-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-player', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO ClubMember (PersonID, DateJoined, Gender)
        VALUES (person_id, CURDATE(), IF(i = 3, 'Female', 'Male'));
        SET member_id = LAST_INSERT_ID();
        INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
        VALUES (member_id, IF(i = 2, loc_b, loc_a), CURDATE());
        IF i <> 4 THEN
            INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
            VALUES (member_id, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');
            IF NOT IsMemberActive(member_id, session_day) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Test setup: paid player is not active';
            END IF;
        END IF;
        IF i = 1 THEN SET m1 = member_id;
        ELSEIF i = 2 THEN SET m2 = member_id;
        ELSEIF i = 3 THEN SET m3 = member_id;
        ELSEIF i = 4 THEN SET m4 = member_id;
        END IF;
        SET i = i + 1;
    END WHILE;

    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_a, m1, 'Point Guard');
    -- 4a Change referenced team location: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Team SET LocationID = loc_b WHERE TeamID = team_a;
    END;
    SELECT '4a Change referenced team location' AS Test,
           IF(rejected AND err = 'Remove all team formations before changing team location', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 4b Change formation team with assigned players: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE TeamFormation SET TeamID = team_c WHERE FormationID = form_a;
    END;
    SELECT '4b Change formation team with assigned players' AS Test,
           IF(rejected AND err = 'Remove player assignments before changing team or session', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    DELETE FROM Session WHERE SessionID = session_a;
    SELECT '4c Scheduled session cascade' AS Test, IF(NOT EXISTS (SELECT 1 FROM Session WHERE SessionID = session_a) AND NOT EXISTS (SELECT 1 FROM TeamFormation WHERE FormationID = form_a) AND NOT EXISTS (SELECT 1 FROM PlayerAssignment WHERE FormationID = form_a) AND EXISTS (SELECT 1 FROM Team WHERE TeamID = team_a) AND EXISTS (SELECT 1 FROM ClubMember WHERE MemberNo = m1), 'PASS', 'FAIL') AS Result;

    UPDATE Team SET LocationID = loc_b WHERE TeamID = team_a;
    SELECT '4d Change unreferenced team location' AS Test, IF(EXISTS (SELECT 1 FROM Team WHERE TeamID = team_a AND LocationID = loc_b), 'PASS', 'FAIL') AS Result;


    ROLLBACK;
END$$
DELIMITER ;
CALL test_key_team_and_cascade();
DROP PROCEDURE IF EXISTS test_key_team_and_cascade;

-- ============================================================================
-- Test 5: completeness, status transitions, scores, and historical protection.
DROP PROCEDURE IF EXISTS test_key_session_lifecycle;
DELIMITER $$
CREATE PROCEDURE test_key_session_lifecycle()
BEGIN
    DECLARE tag CHAR(36) DEFAULT (UUID());
    DECLARE ssn_value CHAR(11) DEFAULT '99900000001';
    DECLARE err TEXT;
    DECLARE rejected BOOLEAN;
    DECLARE i INT DEFAULT 1;
    DECLARE person_id INT;
    DECLARE member_id INT;
    DECLARE coach_a INT;
    DECLARE coach_b INT;
    DECLARE loc_a INT;
    DECLARE loc_b INT;
    DECLARE team_a INT;
    DECLARE team_b INT;
    DECLARE team_c INT;
    DECLARE session_a INT;
    DECLARE session_b INT;
    DECLARE form_a INT;
    DECLARE form_b INT;
    DECLARE form_c INT;
    DECLARE start_at DATETIME;
    DECLARE session_day DATE;
    DECLARE m1 INT;
    DECLARE m2 INT;
    DECLARE m3 INT;
    DECLARE m4 INT;
    DECLARE position_name VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        ROLLBACK;
        SELECT 'FAIL' AS Result, err AS UnexpectedError;
    END;

    START TRANSACTION;
    IF NOT EXISTS (SELECT 1 FROM PostalArea WHERE PostalCode = 'H9Z 9Z9') THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 A ', tag), 'Branch', '100 Test Street', 'H9Z 9Z9', 100);
    SET loc_a = LAST_INSERT_ID();
    INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
    VALUES (CONCAT('upc353_2 B ', tag), 'Branch', '200 Test Street', 'H9Z 9Z9', 100);
    SET loc_b = LAST_INSERT_ID();

    INSERT INTO Team (TeamName, LocationID) VALUES ('Test A', loc_a);
    SET team_a = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test B', loc_b);
    SET team_b = LAST_INSERT_ID();
    INSERT INTO Team (TeamName, LocationID) VALUES ('Test C', loc_a);
    SET team_c = LAST_INSERT_ID();

    -- Create two independent coaches.
    SET i = 1;
    WHILE i <= 2 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Coach', '1985-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-coach', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO Personnel (PersonID, Role, Mandate) VALUES (person_id, 'Coach', 'Volunteer');
        INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
        VALUES (person_id, IF(i = 1, loc_a, loc_b), 'Other', CURDATE());
        IF i = 1 THEN SET coach_a = person_id; ELSE SET coach_b = person_id; END IF;
        SET i = i + 1;
    END WHILE;

    -- Start is 30 minutes from now, inside the permitted one-hour window.
    SET start_at = DATE_ADD(NOW(), INTERVAL 30 MINUTE);
    SET session_day = DATE(start_at);
    INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
    VALUES (session_day, TIME(start_at), 'Game', '100 Test Street');
    SET session_a = LAST_INSERT_ID();
    INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
    VALUES (team_a, session_a, coach_a);
    SET form_a = LAST_INSERT_ID();

    -- Create ten eligible players, five for each location.
    SET i = 1;
    WHILE i <= 10 DO
        WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = ssn_value) DO
            SET ssn_value = LPAD(CAST(ssn_value AS UNSIGNED) + 1, 11, '0');
        END WHILE;
        INSERT INTO Person (FirstName, LastName, DOB, SSN, PhoneNumber, EmailAddress, Street, PostalCode)
        VALUES ('Test', 'Player', '1990-01-01', ssn_value, '5140000000',
                CONCAT(tag, '-player', i, '@example.com'), '100 Test Street', 'H9Z 9Z9');
        SET person_id = LAST_INSERT_ID();
        INSERT INTO ClubMember (PersonID, DateJoined, Gender)
        VALUES (person_id, CURDATE(), 'Male');
        SET member_id = LAST_INSERT_ID();
        INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
        VALUES (member_id, IF(i <= 5, loc_a, loc_b), CURDATE());

            INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
            VALUES (member_id, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');
            IF NOT IsMemberActive(member_id, session_day) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Test setup: paid player is not active';
            END IF;

        IF i = 1 THEN SET m1 = member_id;
        ELSEIF i = 2 THEN SET m2 = member_id;
        ELSEIF i = 3 THEN SET m3 = member_id;
        ELSEIF i = 4 THEN SET m4 = member_id;
        END IF;
        -- Leave formation B incomplete until the test explicitly fills it.
        IF i = 6 THEN
            INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
            VALUES (team_b, session_a, coach_b);
            SET form_b = LAST_INSERT_ID();
        END IF;
        SET position_name = ELT(MOD(i - 1, 5) + 1,
            'Point Guard', 'Shooting Guard', 'Small Forward', 'Power Forward', 'Center');
        IF i < 10 THEN
            INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
            VALUES (IF(i <= 5, form_a, form_b), member_id, position_name);
        END IF;
        SET i = i + 1;
    END WHILE;

    -- 5a Direct transition to Completed: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET Status = 'Completed' WHERE SessionID = session_a;
    END;
    SELECT '5a Direct transition to Completed' AS Test,
           IF(rejected AND err = 'A scheduled session must transition to InProgress first', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5b Score before start: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE TeamFormation SET Score = 0 WHERE FormationID = form_a;
    END;
    SELECT '5b Score before start' AS Test,
           IF(rejected AND err = 'Score cannot be recorded before the session starts', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5c Missing Center in second formation: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET Status = 'InProgress' WHERE SessionID = session_a;
    END;
    SELECT '5c Missing Center in second formation' AS Test,
           IF(rejected AND err = 'All five positions must be filled in both formations', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- member_id is the tenth player (the missing Center).
    INSERT INTO PlayerAssignment (FormationID, MemberNo, Position) VALUES (form_b, member_id, 'Center');
    -- 5c-extra Start more than one hour early: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET SessionDate = DATE(DATE_ADD(NOW(), INTERVAL 2 HOUR)), SessionStartTime = TIME(DATE_ADD(NOW(), INTERVAL 2 HOUR)), Status = 'InProgress' WHERE SessionID = session_a;
    END;
    SELECT '5c-extra Start more than one hour early' AS Test,
           IF(rejected AND err = 'A session cannot start more than one hour early', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    UPDATE Session SET Status = 'InProgress' WHERE SessionID = session_a;
    SELECT '5d Start complete session' AS Test, IF(EXISTS (SELECT 1 FROM Session WHERE SessionID = session_a AND Status = 'InProgress'), 'PASS', 'FAIL') AS Result;

    -- 5e Cannot return to Scheduled: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET Status = 'Scheduled' WHERE SessionID = session_a;
    END;
    SELECT '5e Cannot return to Scheduled' AS Test,
           IF(rejected AND err = 'An in-progress session can only be completed', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5f Cannot delete started session: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        DELETE FROM Session WHERE SessionID = session_a;
    END;
    SELECT '5f Cannot delete started session' AS Test,
           IF(rejected AND err = 'Only scheduled sessions can be deleted', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5g Cannot delete started team: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        DELETE FROM Team WHERE TeamID = team_a;
    END;
    SELECT '5g Cannot delete started team' AS Test,
           IF(rejected AND err = 'A team associated with a started session cannot be deleted', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5h Cannot delete started formation: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        DELETE FROM TeamFormation WHERE FormationID = form_a;
    END;
    SELECT '5h Cannot delete started formation' AS Test,
           IF(rejected AND err = 'Only scheduled team formations can be deleted', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5i Cannot remove started player: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        DELETE FROM PlayerAssignment WHERE FormationID = form_a AND MemberNo = m1;
    END;
    SELECT '5i Cannot remove started player' AS Test,
           IF(rejected AND err = 'Player assignments cannot be deleted once a session has started', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5j Cannot complete without scores: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET Status = 'Completed' WHERE SessionID = session_a;
    END;
    SELECT '5j Cannot complete without scores' AS Test,
           IF(rejected AND err = 'Both teams must have a score before completion', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    UPDATE TeamFormation SET Score = 80 WHERE FormationID = form_a;
    UPDATE TeamFormation SET Score = 72 WHERE FormationID = form_b;
    UPDATE Session SET Status = 'Completed' WHERE SessionID = session_a;
    SELECT '5k Complete scored session' AS Test, IF(EXISTS (SELECT 1 FROM Session WHERE SessionID = session_a AND Status = 'Completed'), 'PASS', 'FAIL') AS Result;

    -- 5l Completed score immutable: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE TeamFormation SET Score = 81 WHERE FormationID = form_a;
    END;
    SELECT '5l Completed score immutable' AS Test,
           IF(rejected AND err = 'A completed team formation cannot be updated', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5m Completed session immutable: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Session SET Address = 'New Address' WHERE SessionID = session_a;
    END;
    SELECT '5m Completed session immutable' AS Test,
           IF(rejected AND err = 'A completed session cannot be updated', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5n Completed team immutable: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE Team SET TeamName = 'Renamed' WHERE TeamID = team_a;
    END;
    SELECT '5n Completed team immutable' AS Test,
           IF(rejected AND err = 'A team associated with a started session cannot be updated', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;

    -- 5o Completed player immutable: expected rejection.
    SAVEPOINT before_attempt;
    SET rejected = FALSE;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        BEGIN
            GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
            SET rejected = TRUE;
        END;
        UPDATE PlayerAssignment SET Position = 'Center' WHERE FormationID = form_a AND MemberNo = m1;
    END;
    SELECT '5o Completed player immutable' AS Test,
           IF(rejected AND err = 'Player assignments cannot be updated once a session has started', 'PASS', 'FAIL') AS Result,
           COALESCE(err, 'Operation accepted unexpectedly') AS Actual;
    ROLLBACK TO SAVEPOINT before_attempt;
    RELEASE SAVEPOINT before_attempt;


    ROLLBACK;
END$$
DELIMITER ;
CALL test_key_session_lifecycle();
DROP PROCEDURE IF EXISTS test_key_session_lifecycle;
