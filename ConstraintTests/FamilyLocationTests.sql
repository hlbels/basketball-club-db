USE upc353_2;

DROP PROCEDURE IF EXISTS test_famloc_overlap_insert;

DELIMITER $$
-- tests to make sure family members don't have overlapping association with same or different locations on insert
CREATE PROCEDURE test_famloc_overlap_insert()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_Location1 INT;
    DECLARE v_Location2 INT;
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
           v_ErrorMessage = 'Family member has an overlapping location association'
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

    -- Create first branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'FL Test Branch 1'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('FL Test Branch 1', 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location1
    FROM Location
    WHERE Name = 'FL Test Branch 1';

    -- Create second branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'FL Test Branch 2'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('FL Test Branch 2', 'Branch',
             '200 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location2
    FROM Location
    WHERE Name = 'FL Test Branch 2';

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
        ('Test', 'FamilyMember', '1990-01-01', v_SSN,
         '5140000001', 'fl.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a family member.
    INSERT INTO FamilyMember (PersonID)
    VALUES (v_PersonID);

    -- Insert a valid location association.
    INSERT INTO FamilyLocation
        (PersonID, LocationID, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location1,
         '2026-01-01', '2026-06-30');

    -- TEST: Insert an overlapping location association.
    SET v_TestStarted = TRUE;

    INSERT INTO FamilyLocation
        (PersonID, LocationID, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location2,
         '2026-05-01', '2026-08-31');

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Overlapping location association was accepted' AS Message;

END$$

DELIMITER ;

CALL test_famloc_overlap_insert();

DROP PROCEDURE IF EXISTS test_famloc_overlap_insert;




USE upc353_2;

DROP PROCEDURE IF EXISTS test_famloc_overlap_update;

DELIMITER $$
-- test to make sure, no overlapping family associations can exist after update
CREATE PROCEDURE test_famloc_overlap_update()
BEGIN
    DECLARE v_PersonID INT;
    DECLARE v_Location1 INT;
    DECLARE v_Location2 INT;
    DECLARE v_FamilyLocationID INT;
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
           v_ErrorMessage = 'Family member has an overlapping location association'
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

    -- Create first branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'FL Test Branch 1'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('FL Test Branch 1', 'Branch',
             '100 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location1
    FROM Location
    WHERE Name = 'FL Test Branch 1';

    -- Create second branch if it does not exist.
    IF NOT EXISTS (
        SELECT 1 FROM Location
        WHERE Name = 'FL Test Branch 2'
    ) THEN
        INSERT INTO Location
            (Name, Type, Street, PostalCode, MaxCapacity)
        VALUES
            ('FL Test Branch 2', 'Branch',
             '200 Test Street', 'H9Z 9Z9', 100);
    END IF;

    SELECT LocationID INTO v_Location2
    FROM Location
    WHERE Name = 'FL Test Branch 2';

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
        ('Test', 'FamilyMember', '1990-01-01', v_SSN,
         '5140000001', 'fl.test@example.com',
         '300 Test Street', 'H9Z 9Z9');

    SET v_PersonID = LAST_INSERT_ID();

    -- Register the person as a family member.
    INSERT INTO FamilyMember (PersonID)
    VALUES (v_PersonID);

    -- Insert first valid location association.
    INSERT INTO FamilyLocation
        (PersonID, LocationID, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location1,
         '2026-01-01', '2026-06-30');

    -- Insert second valid, non-overlapping association.
    INSERT INTO FamilyLocation
        (PersonID, LocationID, StartDate, EndDate)
    VALUES
        (v_PersonID, v_Location2,
         '2026-07-01', '2026-12-31');

    SET v_FamilyLocationID = LAST_INSERT_ID();

    -- TEST: Update the second association to create an overlap.
    SET v_TestStarted = TRUE;

    UPDATE FamilyLocation
    SET StartDate = '2026-05-01'
    WHERE FamilyLocationID = v_FamilyLocationID;

    ROLLBACK;

    SELECT 'FAIL' AS Result,
           'Overlapping location update was accepted' AS Message;

END$$

DELIMITER ;

CALL test_famloc_overlap_update();

DROP PROCEDURE IF EXISTS test_famloc_overlap_update;