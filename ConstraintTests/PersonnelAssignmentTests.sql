USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_overlap_insert;

DELIMITER $$
-- test to check to make sure, there can't be overlapping personnel assignment
CREATE PROCEDURE test_pa_overlap_insert()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_Location1 INT;
    DECLARE v_Location2 INT;
    DECLARE v_SSN CHAR(11) DEFAULT '99900000001';
    DECLARE v_ErrorMessage TEXT;
    DECLARE v_TestStarted BOOLEAN DEFAULT FALSE;

    -- Catch any exception and roll back.
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1
            v_ErrorMessage = MESSAGE_TEXT;

        ROLLBACK;

        IF v_TestStarted = TRUE AND
           v_ErrorMessage = 'Personnel assignment periods cannot overlap' -- need to be careful here, because this is hardcoded
        THEN
            SELECT 'PASS' AS Result, v_ErrorMessage AS Message;
        ELSE
            SELECT 'FAIL' AS Result, v_ErrorMessage AS Message;
        END IF;
    END;

    START TRANSACTION;

    -- Preparation: Create postal area if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM PostalArea
        WHERE PostalCode = 'H9Z 9Z9'
    ) THEN
        INSERT INTO PostalArea (PostalCode, City, Province)
        VALUES ('H9Z 9Z9', 'Montreal', 'QC');
    END IF;

    -- Create first branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'PA Test Branch 1'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('PA Test Branch 1', 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location1
    FROM Location
    WHERE Name = 'PA Test Branch 1';

    -- Create second branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'PA Test Branch 2'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('PA Test Branch 2', 'Branch',
             '200 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location2
    FROM Location
    WHERE Name = 'PA Test Branch 2';

    -- Find an unused SSN to create an independent person.
    WHILE EXISTS (
        SELECT 1 FROM Person WHERE SSN = v_SSN
    ) DO
        SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
    END WHILE;

    -- Create person.
    INSERT INTO Person
        (FirstName, LastName, DOB, SSN, PhoneNumber,
         EmailAddress, Street, PostalCode)
    VALUES
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as personnel.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Coach', 'Salaried');

    -- Insert a valid assignment.
    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location1, 'Other',
         '2026-01-01', '2026-06-30');

    -- TEST: Attempt to insert an overlapping assignment.
    SET v_TestStarted = TRUE;

    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location2, 'Other',
         '2026-05-01', '2026-08-31');

    -- Reached only if the trigger fails to reject the insertion.
    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Overlapping assignment was accepted' AS Message;

END$$

DELIMITER ;

CALL test_pa_overlap_insert();

DROP PROCEDURE IF EXISTS test_pa_overlap_insert;



USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_overlap_update;

DELIMITER $$
-- test to make sure, there can't be overlapping personnel assignment after update
CREATE PROCEDURE test_pa_overlap_update()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_Location1 INT;
    DECLARE v_Location2 INT;
    DECLARE v_AssignmentID INT;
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
           v_ErrorMessage = 'Personnel assignment periods cannot overlap'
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

    -- Create first location if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'PA Test Branch 1'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('PA Test Branch 1', 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location1
    FROM Location
    WHERE Name = 'PA Test Branch 1';

    -- Create second location if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'PA Test Branch 2'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('PA Test Branch 2', 'Branch',
             '200 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location2
    FROM Location
    WHERE Name = 'PA Test Branch 2';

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
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as personnel.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Coach', 'Salaried');

    -- Insert first valid assignment.
    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location1, 'Other',
         '2026-01-01', '2026-06-30');

    -- Insert second valid, non-overlapping assignment.
    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location2, 'Other',
         '2026-07-01', '2026-12-31');

    SET v_AssignmentID = LAST_INSERT_ID();

    -- TEST: Update second assignment to create an overlap.
    SET v_TestStarted = TRUE;

    UPDATE PersonnelAssignment
    SET StartDate = '2026-05-01'
    WHERE AssignmentID = v_AssignmentID;

    -- Reached only if the trigger accepts the invalid update.
    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Overlapping assignment update was accepted' AS Message;

END$$

DELIMITER ;

CALL test_pa_overlap_update();

DROP PROCEDURE IF EXISTS test_pa_overlap_update;



USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_head_position_insert;

DELIMITER $$
-- test to see, only head branch specific positions can't be assigned to other branch
CREATE PROCEDURE test_pa_head_position_insert()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_LocationID INT;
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
           v_ErrorMessage = 'This position is restricted to the Head location'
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

    -- Find an existing Branch location.
    SELECT MIN(LocationID) INTO v_LocationID
    FROM Location
    WHERE Type = 'Branch';

    -- Create a Branch if none exists.
    IF v_LocationID IS NULL THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            (CONCAT('PA Test Branch ', UUID()), 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);

        SET v_LocationID = LAST_INSERT_ID();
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
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as personnel.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Administrator', 'Salaried');

    -- TEST: Assign a Head-only position to a Branch.
    SET v_TestStarted = TRUE;

    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_LocationID, 'Treasurer',
         '2026-01-01', NULL);

    -- Reached only if the invalid assignment is accepted.
    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Head-only position was assigned to a Branch' AS Message;

END$$

DELIMITER ;

CALL test_pa_head_position_insert();

DROP PROCEDURE IF EXISTS test_pa_head_position_insert;



USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_head_position_update;

DELIMITER $$
-- test to make sure, updating to set a head only position at a branch
-- the update should be restricted
CREATE PROCEDURE test_pa_head_position_update()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_LocationID INT;
    DECLARE v_AssignmentID INT;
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
           v_ErrorMessage = 'This position is restricted to the Head location'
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

    -- Find an existing Branch location.
    SELECT MIN(LocationID) INTO v_LocationID
    FROM Location
    WHERE Type = 'Branch';

    -- Create a Branch if none exists.
    IF v_LocationID IS NULL THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            (CONCAT('PA Test Branch ', UUID()), 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);

        SET v_LocationID = LAST_INSERT_ID();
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
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as personnel.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Administrator', 'Salaried');

    -- Insert a valid assignment at the Branch.
    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_LocationID, 'Other',
         '2026-01-01', NULL);

    SET v_AssignmentID = LAST_INSERT_ID();

    -- TEST: Change the position to a Head-only position.
    SET v_TestStarted = TRUE;

    UPDATE PersonnelAssignment
    SET Position = 'Treasurer'
    WHERE AssignmentID = v_AssignmentID;

    -- Reached only if the invalid update is accepted.
    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Head-only position update was accepted' AS Message;

END$$

DELIMITER ;

CALL test_pa_head_position_update();

DROP PROCEDURE IF EXISTS test_pa_head_position_update;




USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_gm_role_insert;

DELIMITER $$

-- trying to set a coach as an GenerateManager of the HeadBranch
CREATE PROCEDURE test_pa_gm_role_insert()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_LocationID INT;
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
           v_ErrorMessage = 'General Manager must have Administrator role'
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

    -- Find the existing Head location.
    SELECT MIN(LocationID) INTO v_LocationID
    FROM Location
    WHERE Type = 'Head';

    -- Create a Head location if none exists.
    IF v_LocationID IS NULL THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            (CONCAT('PA Test Head ', UUID()), 'Head',
             '100 Test Street', 'H9Z 9Z9', 100);

        SET v_LocationID = LAST_INSERT_ID();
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
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a Coach.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Coach', 'Salaried');

    -- TEST: Assign a Coach as General Manager.
    SET v_TestStarted = TRUE;

    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_LocationID, 'General Manager',
         '2026-01-01', NULL);

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Non-Administrator was assigned as General Manager' AS Message;

END$$

DELIMITER ;

CALL test_pa_gm_role_insert();

DROP PROCEDURE IF EXISTS test_pa_gm_role_insert;



USE upc353_2;

DROP PROCEDURE IF EXISTS test_pa_gm_role_update;

DELIMITER $$
-- to make sure after an updating an non administrator personnel to GeneralManager of HeadLocation
CREATE PROCEDURE test_pa_gm_role_update()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_LocationID INT;
    DECLARE v_AssignmentID INT;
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
           v_ErrorMessage = 'General Manager must have Administrator role'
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

    -- Find the existing Head location.
    SELECT MIN(LocationID) INTO v_LocationID
    FROM Location
    WHERE Type = 'Head';

    -- Create a Head location if none exists.
    IF v_LocationID IS NULL THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            (CONCAT('PA Test Head ', UUID()), 'Head',
             '100 Test Street', 'H9Z 9Z9', 100);

        SET v_LocationID = LAST_INSERT_ID();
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
        ('Test', 'Personnel', '1990-01-01', v_SSN,
         '5140000001', 'pa.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a Coach.
    INSERT INTO Personnel (PersonID, Role, Mandate)
    VALUES (v_PersonID, 'Coach', 'Salaried');

    -- Create a valid assignment.
    INSERT INTO PersonnelAssignment
        (PersonID, LocationID, Position, StartDate, EndDate)
    VALUES
        (v_PersonID, v_LocationID, 'Other',
         '2026-01-01', NULL);

    SET v_AssignmentID = LAST_INSERT_ID();

    -- TEST: Change the Coach's position to General Manager.
    SET v_TestStarted = TRUE;

    UPDATE PersonnelAssignment
    SET Position = 'General Manager'
    WHERE AssignmentID = v_AssignmentID;

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Non-Administrator was made General Manager' AS Message;

END$$

DELIMITER ;

CALL test_pa_gm_role_update();

DROP PROCEDURE IF EXISTS test_pa_gm_role_update;



