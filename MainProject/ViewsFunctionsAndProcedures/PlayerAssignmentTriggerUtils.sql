use upc353_2;
-- Central, database-wide constants (one row, no base table).
-- MinimumSessionTimeDifference is measured in seconds.
CREATE OR REPLACE VIEW PlayerAssignmentConstants AS
SELECT
    10800 AS MinimumSessionTimeDifference,
    'Player must belong to the same location as the team' AS ErrorDifferentLocation,
    'Player gender must be specified' AS ErrorMissingGender,
    'All players in a formation must have the same gender' AS ErrorDifferentGender,
    'Player has another session within three hours' AS ErrorSessionTimeConflict,
    'Player is not active for the session date' AS ErrorInactiveMember,
    'Players can only be assigned to scheduled sessions' AS ErrorSessionNotScheduled,
    'Player assignments cannot be updated once a session has started' AS ErrorUpdateAfterSessionStart,
    'Player assignments cannot be deleted once a session has started' AS ErrorDeleteAfterSessionStart;


DROP PROCEDURE IF EXISTS ValidatePlayerAssignment;
DROP PROCEDURE IF EXISTS ValidatePlayerLocation;
DROP PROCEDURE IF EXISTS ValidatePlayerGender;
DROP PROCEDURE IF EXISTS ValidatePlayerSessionTime;
DROP PROCEDURE IF EXISTS ValidatePlayerActivity;



DELIMITER $$

-- Check that the member belongs to the team's location on the session date.
CREATE PROCEDURE ValidatePlayerLocation(
    IN p_MemberNo INT,
    IN p_LocationID INT,
    IN p_SessionDate DATE
)
BEGIN
    DECLARE v_ErrorMessage VARCHAR(128);

    IF NOT EXISTS (
        SELECT 1
        FROM MemberLocation
        WHERE MemberNo = p_MemberNo
          AND LocationID = p_LocationID
          AND StartDate <= p_SessionDate
          AND (EndDate IS NULL OR EndDate >= p_SessionDate)
    ) THEN
        SELECT ErrorDifferentLocation INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;
    END IF;
END$$

/*
Check that all members of the formation have the same gender.
we first select the member, in question's, gender into a temp variable
then we check, in the formation, the member is being assigned, is there any other player assignee with a different gender.
To achieve that we join ClubMember (which has the gender) with PlayerAssignment (on MemberNo) and only keep the records
for the formation passed.
Important: we must exclude checking the old row that is being replaced in an update operation
*/
CREATE PROCEDURE ValidatePlayerGender(
    IN p_FormationID INT,
    IN p_MemberNo INT,
    IN p_OldFormationID INT,
    IN p_OldMemberNo INT
)
BEGIN
    DECLARE v_Gender VARCHAR(10);
    DECLARE v_ErrorMessage VARCHAR(128);

    SELECT Gender INTO v_Gender
    FROM ClubMember
    WHERE MemberNo = p_MemberNo;

    IF v_Gender IS NULL THEN
        SELECT ErrorMissingGender INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM PlayerAssignment pa
        JOIN ClubMember cm ON pa.MemberNo = cm.MemberNo
        WHERE pa.FormationID = p_FormationID
          AND (cm.Gender IS NULL OR cm.Gender <> v_Gender)
          AND NOT (
              pa.FormationID <=> p_OldFormationID
              AND pa.MemberNo <=> p_OldMemberNo
          )
    ) THEN
        SELECT ErrorDifferentGender INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;
    END IF;
END$$


/*
    To prevent player form being assigned to a session not 3 hours apart from another session.
    for a certain member, we go through all their session times and compare to the session time being passed
*/
CREATE PROCEDURE ValidatePlayerSessionTime(
    IN p_MemberNo INT,
    IN p_SessionDate DATE,
    IN p_SessionTime TIME,
    IN p_OldFormationID INT,
    IN p_OldMemberNo INT
)
BEGIN
    DECLARE v_MinimumTimeDifference INT;
    DECLARE v_ErrorMessage VARCHAR(128);

    SELECT MinimumSessionTimeDifference INTO v_MinimumTimeDifference
    FROM PlayerAssignmentConstants;

    IF EXISTS (
        SELECT 1
        FROM PlayerAssignment pa
        JOIN TeamFormation tf ON pa.FormationID = tf.FormationID
        JOIN Session s ON tf.SessionID = s.SessionID
        WHERE pa.MemberNo = p_MemberNo
          AND s.SessionDate = p_SessionDate
          AND ABS(
              TIME_TO_SEC(s.SessionStartTime)
              - TIME_TO_SEC(p_SessionTime)
          ) < v_MinimumTimeDifference
          -- extremely paramount we must avoid checking against the same records
          AND NOT (
              pa.FormationID <=> p_OldFormationID
              AND pa.MemberNo <=> p_OldMemberNo
          )
    ) THEN
        SELECT ErrorSessionTimeConflict INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;
    END IF;
END$$

-- Check membership eligibility on the session date.
CREATE PROCEDURE ValidatePlayerActivity(
    IN p_MemberNo INT,
    IN p_SessionDate DATE
)
BEGIN
    DECLARE v_ErrorMessage VARCHAR(128);

    IF NOT IsMemberActive(p_MemberNo, p_SessionDate) THEN
        SELECT ErrorInactiveMember INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;
    END IF;
END$$

-- Combined Procedure
CREATE PROCEDURE ValidatePlayerAssignment(
    IN p_FormationID INT,
    IN p_MemberNo INT,
    IN p_OldFormationID INT,
    IN p_OldMemberNo INT
)
BEGIN
    DECLARE v_LocationID INT;
    DECLARE v_SessionDate DATE;
    DECLARE v_SessionTime TIME;

    -- first gather the session data the player is to be assigned
    SELECT t.LocationID, s.SessionDate, s.SessionStartTime
    INTO v_LocationID, v_SessionDate, v_SessionTime
    FROM TeamFormation tf
    JOIN Team t ON tf.TeamID = t.TeamID
    JOIN Session s ON tf.SessionID = s.SessionID
    WHERE tf.FormationID = p_FormationID;

    CALL ValidatePlayerLocation(
        p_MemberNo, v_LocationID, v_SessionDate
    );

    CALL ValidatePlayerGender(
        p_FormationID, p_MemberNo,
        p_OldFormationID, p_OldMemberNo
    );

    CALL ValidatePlayerSessionTime(
        p_MemberNo, v_SessionDate, v_SessionTime,
        p_OldFormationID, p_OldMemberNo
    );

    CALL ValidatePlayerActivity(
        p_MemberNo, v_SessionDate
    );
END$$

DELIMITER ;
