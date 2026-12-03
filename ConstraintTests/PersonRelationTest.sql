USE upc353_2;

SELECT * FROM Person
WHERE PersonID = -353001
   OR SSN = '999-999-001';

-- very important please run this
INSERT Into postalarea (PostalCode, City, Province)
VALUES ('HDH 0T1', 'Montreal', 'QC');

SET @PostalCode = (SELECT PostalCode FROM PostalArea LIMIT 1);

-- inserting a person younger than 6 years, expected insertion rejected
-- expected error, person must be atleast 6 years old
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 5 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

ROLLBACK;

-- inserting a person exactly six years old
-- expected operation to be successful
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 6 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

SELECT * FROM Person WHERE PersonID = -353001;

ROLLBACK;

-- inserting a person older than 6 years old
-- expected to pass
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 25 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

SELECT * FROM Person WHERE PersonID = -353001;

ROLLBACK;

-- test to update a person DOB to be less than 6 years old
-- insertion accepted, updated failed
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 25 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

UPDATE Person
SET DOB = DATE_SUB(CURDATE(), INTERVAL 5 YEAR)
WHERE PersonID = -353001;

SELECT * FROM Person WHERE PersonID = -353001;

ROLLBACK;

-- test to update a person after inserting to exactly 6 years old
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 25 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

UPDATE Person
SET DOB = DATE_SUB(CURDATE(), INTERVAL 6 YEAR)
WHERE PersonID = -353001;

SELECT * FROM Person WHERE PersonID = -353001;

ROLLBACK;

-- updating a person's DOB after inserting, keeping age over 6;
START TRANSACTION;

INSERT INTO Person (
    PersonID, FirstName, LastName, DOB,
    SSN, PhoneNumber, EmailAddress, Street, PostalCode
)
VALUES (
    -353001, 'Test', 'Person',
    DATE_SUB(CURDATE(), INTERVAL 25 YEAR),
    '999-999-001', '514-555-0100',
    'test@example.com', '123 Test Street', @PostalCode
);

UPDATE Person
SET DOB = DATE_SUB(CURDATE(), INTERVAL 20 YEAR)
WHERE PersonID = -353001;

SELECT * FROM Person WHERE PersonID = -353001;

ROLLBACK;