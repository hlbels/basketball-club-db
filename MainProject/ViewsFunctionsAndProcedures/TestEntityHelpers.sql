USE upc353_2;
-- =====================================================================
-- Reusable helpers for constraint tests.
-- Each helper creates a fully valid entity, including every
-- intermediary row it depends on (postal area, person, location link...).
--
-- None of these helpers COMMIT. Call them inside a test's
-- START TRANSACTION ... ROLLBACK so the database is left untouched.
--
-- Run this file once before running any test file.
-- =====================================================================

DROP FUNCTION IF EXISTS Test_NextFreeSSN;
DROP PROCEDURE IF EXISTS Test_EnsurePostalArea;
DROP PROCEDURE IF EXISTS Test_EnsureLocation;
DROP PROCEDURE IF EXISTS Test_CreatePerson;
DROP PROCEDURE IF EXISTS Test_CreateClubMember;
DROP PROCEDURE IF EXISTS Test_PayMembership;
DROP PROCEDURE IF EXISTS Test_CreateActiveClubMember;
DROP PROCEDURE IF EXISTS Test_CreatePersonnel;
DROP PROCEDURE IF EXISTS Test_CreateFamilyMember;
DROP PROCEDURE IF EXISTS Test_LinkFamilyToMember;
DROP PROCEDURE IF EXISTS Test_CreateTeam;
DROP PROCEDURE IF EXISTS Test_CreateSession;
DROP PROCEDURE IF EXISTS Test_CreateFormation;

DELIMITER $$

-- Returns the first SSN (starting from 99900000001) not used by any person.
CREATE FUNCTION Test_NextFreeSSN()
RETURNS CHAR(11)
READS SQL DATA
BEGIN
	DECLARE v_SSN CHAR(11) DEFAULT '99900000001';

	WHILE EXISTS (SELECT 1 FROM Person WHERE SSN = v_SSN) DO
		SET v_SSN = LPAD(CAST(v_SSN AS UNSIGNED) + 1, 11, '0');
	END WHILE;

	RETURN v_SSN;
END$$


-- Creates the postal area only if it does not already exist.
CREATE PROCEDURE Test_EnsurePostalArea(
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2)
)
BEGIN
	IF NOT EXISTS (
		SELECT 1 FROM PostalArea WHERE PostalCode = p_PostalCode
	) THEN
		INSERT INTO PostalArea (PostalCode, City, Province)
		VALUES (p_PostalCode, p_City, p_Province);
	END IF;
END$$


-- Returns the location with this name, creating it (and its postal area)
-- if it does not exist.
CREATE PROCEDURE Test_EnsureLocation(
	IN p_Name VARCHAR(80),
	IN p_Type VARCHAR(10),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	IN p_MaxCapacity INT,
	OUT p_LocationID INT
)
BEGIN
	SET p_LocationID = (
		SELECT LocationID FROM Location WHERE Name = p_Name
	);

	IF p_LocationID IS NULL THEN
		CALL Test_EnsurePostalArea(p_PostalCode, p_City, p_Province);

		INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
		VALUES (p_Name, p_Type, p_Street, p_PostalCode, p_MaxCapacity);

		SET p_LocationID = LAST_INSERT_ID();
	END IF;
END$$


-- Creates a person and its postal area.
-- Pass NULL as SSN to get an unused one automatically.
CREATE PROCEDURE Test_CreatePerson(
	IN p_FirstName VARCHAR(50),
	IN p_LastName VARCHAR(50),
	IN p_DOB DATE,
	IN p_SSN CHAR(11),
	IN p_MedCardNo VARCHAR(20),
	IN p_PhoneNumber VARCHAR(20),
	IN p_EmailAddress VARCHAR(100),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	OUT p_PersonID INT
)
BEGIN
	CALL Test_EnsurePostalArea(p_PostalCode, p_City, p_Province);

	INSERT INTO Person
		(FirstName, LastName, DOB, SSN, MedCardNo, PhoneNumber,
		 EmailAddress, Street, PostalCode)
	VALUES
		(p_FirstName, p_LastName, p_DOB,
		 COALESCE(p_SSN, Test_NextFreeSSN()), p_MedCardNo, p_PhoneNumber,
		 p_EmailAddress, p_Street, p_PostalCode);

	SET p_PersonID = LAST_INSERT_ID();
END$$


-- Creates person + club member, and links the member to a location
-- starting on the join date (skip the link by passing NULL LocationID).
CREATE PROCEDURE Test_CreateClubMember(
	IN p_FirstName VARCHAR(50),
	IN p_LastName VARCHAR(50),
	IN p_DOB DATE,
	IN p_SSN CHAR(11),
	IN p_MedCardNo VARCHAR(20),
	IN p_PhoneNumber VARCHAR(20),
	IN p_EmailAddress VARCHAR(100),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	IN p_Gender VARCHAR(10),
	IN p_DateJoined DATE,
	IN p_LocationID INT,
	OUT p_MemberNo INT
)
BEGIN
	DECLARE v_PersonID INT;

	CALL Test_CreatePerson(
		p_FirstName, p_LastName, p_DOB, p_SSN, p_MedCardNo,
		p_PhoneNumber, p_EmailAddress, p_Street,
		p_PostalCode, p_City, p_Province, v_PersonID
	);

	INSERT INTO ClubMember (PersonID, DateJoined, Gender)
	VALUES (v_PersonID, p_DateJoined, p_Gender);

	SET p_MemberNo = LAST_INSERT_ID();

	IF p_LocationID IS NOT NULL THEN
		INSERT INTO MemberLocation (MemberNo, LocationID, StartDate)
		VALUES (p_MemberNo, p_LocationID, p_DateJoined);
	END IF;
END$$


-- Pays the full required fee for a membership year in one cash payment.
CREATE PROCEDURE Test_PayMembership(
	IN p_MemberNo INT,
	IN p_MembershipYear INT,
	IN p_PaymentDate DATE
)
BEGIN
	INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
	VALUES (
		p_MemberNo, p_PaymentDate, p_MembershipYear,
		GetRequiredMembershipFee(p_MemberNo, p_MembershipYear), 'Cash'
	);
END$$


-- Creates a club member who joined today, is linked to the location
-- and has paid this year's fee, so IsMemberActive is TRUE.
CREATE PROCEDURE Test_CreateActiveClubMember(
	IN p_FirstName VARCHAR(50),
	IN p_LastName VARCHAR(50),
	IN p_DOB DATE,
	IN p_SSN CHAR(11),
	IN p_MedCardNo VARCHAR(20),
	IN p_PhoneNumber VARCHAR(20),
	IN p_EmailAddress VARCHAR(100),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	IN p_Gender VARCHAR(10),
	IN p_LocationID INT,
	OUT p_MemberNo INT
)
BEGIN
	CALL Test_CreateClubMember(
		p_FirstName, p_LastName, p_DOB, p_SSN, p_MedCardNo,
		p_PhoneNumber, p_EmailAddress, p_Street,
		p_PostalCode, p_City, p_Province,
		p_Gender, CURDATE(), p_LocationID, p_MemberNo
	);

	CALL Test_PayMembership(p_MemberNo, YEAR(CURDATE()), CURDATE());
END$$


-- Creates person + personnel, and assigns them to a location
-- (skip the assignment by passing NULL LocationID).
CREATE PROCEDURE Test_CreatePersonnel(
	IN p_FirstName VARCHAR(50),
	IN p_LastName VARCHAR(50),
	IN p_DOB DATE,
	IN p_SSN CHAR(11),
	IN p_MedCardNo VARCHAR(20),
	IN p_PhoneNumber VARCHAR(20),
	IN p_EmailAddress VARCHAR(100),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	IN p_Role VARCHAR(20),
	IN p_Mandate VARCHAR(10),
	IN p_LocationID INT,
	IN p_Position VARCHAR(20),
	IN p_StartDate DATE,
	OUT p_PersonID INT
)
BEGIN
	CALL Test_CreatePerson(
		p_FirstName, p_LastName, p_DOB, p_SSN, p_MedCardNo,
		p_PhoneNumber, p_EmailAddress, p_Street,
		p_PostalCode, p_City, p_Province, p_PersonID
	);

	INSERT INTO Personnel (PersonID, Role, Mandate)
	VALUES (p_PersonID, p_Role, p_Mandate);

	IF p_LocationID IS NOT NULL THEN
		INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate)
		VALUES (p_PersonID, p_LocationID, COALESCE(p_Position, 'Other'), p_StartDate);
	END IF;
END$$


-- Creates person + family member, and links them to a location
-- (skip the link by passing NULL LocationID).
CREATE PROCEDURE Test_CreateFamilyMember(
	IN p_FirstName VARCHAR(50),
	IN p_LastName VARCHAR(50),
	IN p_DOB DATE,
	IN p_SSN CHAR(11),
	IN p_MedCardNo VARCHAR(20),
	IN p_PhoneNumber VARCHAR(20),
	IN p_EmailAddress VARCHAR(100),
	IN p_Street VARCHAR(100),
	IN p_PostalCode VARCHAR(7),
	IN p_City VARCHAR(50),
	IN p_Province CHAR(2),
	IN p_LocationID INT,
	IN p_StartDate DATE,
	OUT p_PersonID INT
)
BEGIN
	CALL Test_CreatePerson(
		p_FirstName, p_LastName, p_DOB, p_SSN, p_MedCardNo,
		p_PhoneNumber, p_EmailAddress, p_Street,
		p_PostalCode, p_City, p_Province, p_PersonID
	);

	INSERT INTO FamilyMember (PersonID)
	VALUES (p_PersonID);

	IF p_LocationID IS NOT NULL THEN
		INSERT INTO FamilyLocation (PersonID, LocationID, StartDate)
		VALUES (p_PersonID, p_LocationID, p_StartDate);
	END IF;
END$$


-- Links an existing family member to an existing club member.
CREATE PROCEDURE Test_LinkFamilyToMember(
	IN p_MemberNo INT,
	IN p_FamilyPersonID INT,
	IN p_RelationshipType VARCHAR(20),
	IN p_StartDate DATE
)
BEGIN
	INSERT INTO MemberFamily (MemberNo, FamilyPersonID, RelationshipType, StartDate)
	VALUES (p_MemberNo, p_FamilyPersonID, p_RelationshipType, p_StartDate);
END$$


CREATE PROCEDURE Test_CreateTeam(
	IN p_TeamName VARCHAR(80),
	IN p_LocationID INT,
	OUT p_TeamID INT
)
BEGIN
	INSERT INTO Team (TeamName, LocationID)
	VALUES (p_TeamName, p_LocationID);

	SET p_TeamID = LAST_INSERT_ID();
END$$


-- Sessions always start as Scheduled.
CREATE PROCEDURE Test_CreateSession(
	IN p_SessionDate DATE,
	IN p_SessionStartTime TIME,
	IN p_SessionType VARCHAR(10),
	IN p_Address VARCHAR(255),
	OUT p_SessionID INT
)
BEGIN
	INSERT INTO Session (SessionDate, SessionStartTime, SessionType, Address)
	VALUES (p_SessionDate, p_SessionStartTime, p_SessionType, p_Address);

	SET p_SessionID = LAST_INSERT_ID();
END$$


CREATE PROCEDURE Test_CreateFormation(
	IN p_TeamID INT,
	IN p_SessionID INT,
	IN p_HeadCoachID INT,
	OUT p_FormationID INT
)
BEGIN
	INSERT INTO TeamFormation (TeamID, SessionID, HeadCoachID)
	VALUES (p_TeamID, p_SessionID, p_HeadCoachID);

	SET p_FormationID = LAST_INSERT_ID();
END$$

DELIMITER ;


-- =====================================================================
-- Usage example (inside a test procedure):
--
--   START TRANSACTION;
--
--   CALL Test_EnsureLocation('Test Branch A', 'Branch', '100 Test St',
--        'H9Z 9Z9', 'Montreal', 'QC', 100, v_LocationA);
--
--   CALL Test_CreatePersonnel('John', 'Coach', '1985-01-01', NULL, NULL,
--        '5140000000', 'coach@test.com', '100 Test St',
--        'H9Z 9Z9', 'Montreal', 'QC',
--        'Coach', 'Volunteer', v_LocationA, 'Other', CURDATE(), v_CoachID);
--
--   CALL Test_CreateActiveClubMember('Jane', 'Player', '2000-01-01', NULL, NULL,
--        '5140000001', 'jane@test.com', '100 Test St',
--        'H9Z 9Z9', 'Montreal', 'QC', 'Female', v_LocationA, v_MemberNo);
--
--   ... test ...
--
--   ROLLBACK;
-- =====================================================================
