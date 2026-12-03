USE upc353_2;

-- Seed standard categories only if not present.
INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
VALUES ('Minor', 6, 16, 100.00)
ON DUPLICATE KEY UPDATE
    MinAge = 6,
    MaxAge = 16,
    Fee = 100.00;

INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
VALUES ('Major', 17, 9999, 200.00)
ON DUPLICATE KEY UPDATE
    MinAge = 17,
    MaxAge = 9999,
    Fee = 200.00;

-- function to get required membership fee for that year
-- ask chatgpt what happens when membership year is before year joined?
DROP FUNCTION IF EXISTS GetRequiredMembershipFee;

DELIMITER $$

CREATE FUNCTION GetRequiredMembershipFee(
    p_MemberNo INT,
    p_MembershipYear INT
)
RETURNS DECIMAL(8,2)
READS SQL DATA
BEGIN
    DECLARE v_Fee DECIMAL(8,2);

    SELECT MAX(f.Fee)
    INTO v_Fee
    FROM ClubMember cm
    JOIN Person p ON p.PersonID = cm.PersonID
    JOIN MembershipFee f
        ON p_MembershipYear - YEAR(p.DOB)
           BETWEEN f.MinAge AND f.MaxAge
    WHERE cm.MemberNo = p_MemberNo
      AND p_MembershipYear >= YEAR(cm.DateJoined);

    RETURN v_Fee;
END$$

DELIMITER ;


-- function to figure out if a member is active in year x
-- we pass in year x (target year)
-- if x is the year they joined, they must pay the membership up front
-- other year, they need to pay for x-1 years fees to be considered active.
DROP FUNCTION IF EXISTS IsMemberActive;

DELIMITER $$

CREATE FUNCTION IsMemberActive(
    p_MemberNo INT,
    p_TargetDate DATE
)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
    DECLARE v_DateJoined DATE;
    DECLARE v_RequiredYear INT;
    DECLARE v_RequiredFee DECIMAL(8,2);
    DECLARE v_TotalPaid DECIMAL(12,2);

    -- Retrieve the member's registration date.
    SELECT MAX(DateJoined)
    INTO v_DateJoined
    FROM ClubMember
    WHERE MemberNo = p_MemberNo;

    -- A member cannot be active before registering.
    IF p_TargetDate IS NULL OR v_DateJoined IS NULL
       OR p_TargetDate < v_DateJoined THEN
        RETURN FALSE;
    END IF;

    -- First membership year.
    IF YEAR(p_TargetDate) = YEAR(v_DateJoined) THEN

        SET v_RequiredYear = YEAR(p_TargetDate);

    -- Subsequent membership years.
    ELSE

        SET v_RequiredYear = YEAR(p_TargetDate) - 1;

    END IF;

    -- Determine the required membership fee.
    SET v_RequiredFee = GetRequiredMembershipFee(
        p_MemberNo,
        v_RequiredYear
    );

    IF v_RequiredFee IS NULL THEN
        RETURN FALSE;
    END IF;

    -- Calculate total payments for the required year.
    SELECT COALESCE(SUM(Amount), 0)
    INTO v_TotalPaid
    FROM Payment
    WHERE MemberNo = p_MemberNo
      AND MembershipYear = v_RequiredYear
      AND PaymentDate <= LEAST(CURDATE(), p_TargetDate);

    RETURN v_TotalPaid >= v_RequiredFee;

END$$

DELIMITER ;


-- Returning members must be active and paid for the session's membership year.
DROP FUNCTION IF EXISTS CanParticipate;
DELIMITER $$
CREATE FUNCTION CanParticipate(p_MemberNo INT, p_SessionDate DATE)
RETURNS BOOLEAN
READS SQL DATA
BEGIN
    DECLARE requiredFee DECIMAL(8,2);
    DECLARE totalPaid DECIMAL(12,2);
    SET requiredFee = GetRequiredMembershipFee(p_MemberNo, YEAR(p_SessionDate));
    SELECT COALESCE(SUM(Amount), 0) INTO totalPaid
    FROM Payment
    WHERE MemberNo = p_MemberNo AND MembershipYear = YEAR(p_SessionDate)
      AND PaymentDate <= LEAST(CURDATE(), p_SessionDate);
    RETURN IsMemberActive(p_MemberNo, p_SessionDate)
           AND requiredFee IS NOT NULL AND totalPaid >= requiredFee;
END$$
DELIMITER ;

-- 4. VIEW: member status (Active / Inactive)
CREATE OR REPLACE VIEW v_MemberStatus AS
SELECT MemberNo,
       CASE
           WHEN IsMemberActive(MemberNo, CURDATE())
               THEN 'Active'
           ELSE 'Inactive'
       END AS Status
FROM ClubMember;

