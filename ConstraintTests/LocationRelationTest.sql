use upc353_2;

-- adding more than one head location
START TRANSACTION;

-- 1. Preparation
SELECT * FROM Location
WHERE LocationID = -353001
   OR Name = 'Test Location';

-- Create a postal area if it does not exist.
INSERT INTO PostalArea (PostalCode, City, Province)
SELECT 'H3G 1M8', 'Montreal', 'QC'
WHERE NOT EXISTS (
    SELECT 1 FROM PostalArea
    WHERE PostalCode = 'H3G 1M8'
);

-- Create a Head location if none exists.
INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
SELECT 'Test Head', 'Head', '123 Test Street', 'H3G 1M8', 100
WHERE NOT EXISTS (
    SELECT 1 FROM Location WHERE Type = 'Head'
);

-- 2. Testing
-- Expected: Trigger rejects insertion.
INSERT INTO Location (
    LocationID, Name, Type, Street, PostalCode, MaxCapacity
)
VALUES (
    -353001, 'Test Location', 'Head',
    '456 Test Street', 'H3G 1M8', 100
);

ROLLBACK;


-- adding a branch, while a head branch exists then updating the new branch to be the head
-- expected to fail
START TRANSACTION;

-- 1. Preparation

SELECT * FROM Location
WHERE LocationID = -353001
   OR Name = 'Test Location';

INSERT INTO PostalArea (PostalCode, City, Province)
SELECT 'H3G 1M8', 'Montreal', 'QC'
WHERE NOT EXISTS (
    SELECT 1 FROM PostalArea
    WHERE PostalCode = 'H3G 1M8'
);

INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
SELECT 'Test Head', 'Head', '123 Test Street', 'H3G 1M8', 100
WHERE NOT EXISTS (
    SELECT 1 FROM Location WHERE Type = 'Head'
);

INSERT INTO Location (
    LocationID, Name, Type, Street, PostalCode, MaxCapacity
)
VALUES (
    -353001, 'Test Location', 'Branch',
    '456 Test Street', 'H3G 1M8', 100
);

-- 2. Testing
-- Expected: Trigger rejects update.

UPDATE Location
SET Type = 'Head'
WHERE LocationID = -353001;

ROLLBACK;



-- testing to see, if updating a head branch doesn't cause rejection
START TRANSACTION;

-- 1. Preparation

INSERT INTO PostalArea (PostalCode, City, Province)
SELECT 'H3G 1M8', 'Montreal', 'QC'
WHERE NOT EXISTS (
    SELECT 1 FROM PostalArea
    WHERE PostalCode = 'H3G 1M8'
);

INSERT INTO Location (Name, Type, Street, PostalCode, MaxCapacity)
SELECT 'Test Head', 'Head', '123 Test Street', 'H3G 1M8', 100
WHERE NOT EXISTS (
    SELECT 1 FROM Location WHERE Type = 'Head'
);

SET @HeadID = (
    SELECT LocationID FROM Location WHERE Type = 'Head' LIMIT 1
);

SET @OriginalCapacity = (
    SELECT MaxCapacity FROM Location WHERE LocationID = @HeadID
);

-- 2. Testing
-- Expected: Update succeeds.

UPDATE Location
SET MaxCapacity = MaxCapacity + 10
WHERE LocationID = @HeadID;

ROLLBACK;