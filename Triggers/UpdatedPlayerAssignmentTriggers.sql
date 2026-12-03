USE upc353_2;

DROP PROCEDURE IF EXISTS ValidatePlayerAssignment;

DELIMITER $$
-- This procedure checks: If the player being assigned to a team formation has the same location, same gender and the three hour scheduling restriction
CREATE PROCEDURE ValidatePlayerAssignment(
    IN p_FormationID INT,
    IN p_MemberNo INT,
    IN p_OldFormationID INT,
    IN p_OldMemberNo INT
)
-- the code in the following procedure uses the <=> to make sure things like 5 <=> NULL returns false
BEGIN

    DECLARE v_LocationID INT;
    DECLARE v_SessionDate DATE;
    DECLARE v_SessionTime TIME;
    DECLARE v_Gender VARCHAR(10);

    -- Retrieve the formation's location, date and time.

    SELECT t.LocationID, s.SessionDate, s.SessionStartTime
    INTO v_LocationID, v_SessionDate, v_SessionTime
    FROM TeamFormation tf
    JOIN Team t ON tf.TeamID = t.TeamID
    JOIN Session s ON tf.SessionID = s.SessionID
    WHERE tf.FormationID = p_FormationID;


    -- Retrieve the player's gender.

    SELECT Gender
    INTO v_Gender
    FROM ClubMember
    WHERE MemberNo = p_MemberNo;


    -- CONSTRAINT 1:
    -- Player must belong to the team's location
    -- on the date of the session.

    IF NOT EXISTS (
        SELECT 1
        FROM MemberLocation
        WHERE MemberNo = p_MemberNo
          -- making sure the player being assigned to a formation, is associated to the same location as the team under which the formation is being created
          AND LocationID = v_LocationID
          -- the player, being assigned, must have the associate with same location (same location as the team) before the session date
          AND StartDate <= v_SessionDate
          -- similarly, the player being assigned, must remain associated to the same location at the time of the session
          AND (
              EndDate IS NULL
              OR EndDate >= v_SessionDate
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Player must belong to the same location as the team';

    END IF;


    -- CONSTRAINT 2:
    -- All players must have the same gender.

    IF v_Gender IS NULL THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Player gender must be specified';

    END IF;

    IF EXISTS (
        SELECT 1
        -- we join player assignment with club member to figure out if the new player being assigned is the same gender as the rest of the player assignments
        FROM PlayerAssignment pa
        JOIN ClubMember cm ON pa.MemberNo = cm.MemberNo
        -- we exclude players in other formations and look for the other players in the same formation
        WHERE pa.FormationID = p_FormationID
          AND (
              cm.Gender IS NULL
              OR cm.Gender <> v_Gender
          )
          AND NOT (
              pa.FormationID <=> p_OldFormationID
              AND pa.MemberNo <=> p_OldMemberNo
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'All players in a formation must have the same gender';

    END IF;


    -- CONSTRAINT 3:
    -- Sessions on the same day must be at least
    -- three hours apart.

    IF EXISTS (
        SELECT 1
        -- join player assignment with team formation and then to session
        -- after the join is complate, in a single relation, we will have player assignment info and session info together
        FROM PlayerAssignment pa
        JOIN TeamFormation tf
            ON pa.FormationID = tf.FormationID
        JOIN Session s
            ON tf.SessionID = s.SessionID
		-- exclude other members
        WHERE pa.MemberNo = p_MemberNo
		  -- exclude other sessions not in the same day
          AND s.SessionDate = v_SessionDate
          -- exclude other session not within the 3 hour window
          AND ABS(
              TIME_TO_SEC(s.SessionStartTime)
              - TIME_TO_SEC(v_SessionTime)
          ) < 10800
          -- exclude checking with the same record leading to bugs
          AND NOT (
              pa.FormationID <=> p_OldFormationID
              AND pa.MemberNo <=> p_OldMemberNo
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Player has another session within three hours';

    END IF;

    -- constraint 4 -- member needs to be active to participate
    IF NOT CanParticipate(p_MemberNo, v_SessionDate) THEN

    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT =
        'Player is not active for the session date';

    END IF;

END$$

DELIMITER ;


DROP TRIGGER IF EXISTS trg_PlayerAssignment_Insert;

DELIMITER $$
-- player assignment can only be updated when session is scheduled or else no
CREATE TRIGGER trg_PlayerAssignment_Insert
BEFORE INSERT ON PlayerAssignment
FOR EACH ROW
BEGIN

    -- Players can only be assigned to formations
    -- whose associated session is Scheduled.
    IF NOT EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.FormationID = NEW.FormationID
          AND s.Status = 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Players can only be assigned to scheduled sessions';

    END IF;


    -- Validate all existing player assignment constraints.
    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        NULL,
        NULL
    );

END$$

DELIMITER ;


DROP TRIGGER IF EXISTS trg_PlayerAssignment_Update;

DELIMITER $$

CREATE TRIGGER trg_PlayerAssignment_Update
BEFORE UPDATE ON PlayerAssignment
FOR EACH ROW
BEGIN

    -- The original formation must belong to a scheduled session.
    IF NOT EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.FormationID = OLD.FormationID
          AND s.Status = 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Player assignments cannot be updated once a session has started';

    END IF;


    -- The destination formation must also belong
    -- to a scheduled session.
    IF NOT EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.FormationID = NEW.FormationID
          AND s.Status = 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Players can only be assigned to scheduled sessions';

    END IF;


    -- Validate all existing player assignment constraints.
    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        OLD.FormationID,
        OLD.MemberNo
    );

END$$

DELIMITER ;


DROP TRIGGER IF EXISTS trg_PlayerAssignment_Delete;

DELIMITER $$

CREATE TRIGGER trg_PlayerAssignment_Delete
BEFORE DELETE ON PlayerAssignment
FOR EACH ROW
BEGIN

    -- Player assignments can only be deleted
    -- while the associated session is Scheduled.
    IF EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.FormationID = OLD.FormationID
          AND s.Status <> 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Player assignments cannot be deleted once a session has started';

    END IF;

END$$

DELIMITER ;