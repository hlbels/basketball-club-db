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
    IF NOT IsMemberActive(p_MemberNo, v_SessionDate) THEN

    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT =
        'Player is not active for the session date';

    END IF;

END$$

DELIMITER ;

-- Trigger: Before inserting a player assignment
DROP TRIGGER IF EXISTS trg_PlayerAssignment_Insert;

DELIMITER $$

CREATE TRIGGER trg_PlayerAssignment_Insert
BEFORE INSERT ON PlayerAssignment
FOR EACH ROW
BEGIN

    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        NULL,
        NULL
    );

END$$

DELIMITER ;

-- Trigger: Before updating a player assignment
DROP TRIGGER IF EXISTS trg_PlayerAssignment_Update;

DELIMITER $$

CREATE TRIGGER trg_PlayerAssignment_Update
BEFORE UPDATE ON PlayerAssignment
FOR EACH ROW
BEGIN

    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        OLD.FormationID,
        OLD.MemberNo
    );

END$$

DELIMITER ;

-- Trigger: Before inserting a team formation

DROP TRIGGER IF EXISTS trg_TeamFormation_Insert;

DELIMITER $$

CREATE TRIGGER trg_TeamFormation_Insert
BEFORE INSERT ON TeamFormation
FOR EACH ROW
BEGIN

    -- Head coach must have the Coach role.

    IF NOT EXISTS (
        SELECT 1
        FROM Personnel
        WHERE PersonID = NEW.HeadCoachID
          AND Role = 'Coach'
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Head coach must have the Coach role';

    END IF;


    -- A session cannot have more than two teams.

    IF (
        SELECT COUNT(*)
        FROM TeamFormation
        WHERE SessionID = NEW.SessionID
    ) >= 2 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'A session cannot have more than two teams';

    END IF;

END$$

DELIMITER ;

-- Trigger: Before updating a team formation
DROP TRIGGER IF EXISTS trg_TeamFormation_Update;

DELIMITER $$

CREATE TRIGGER trg_TeamFormation_Update
BEFORE UPDATE ON TeamFormation
FOR EACH ROW
BEGIN

    -- Validate the head coach.

    IF NOT EXISTS (
        SELECT 1
        FROM Personnel
        WHERE PersonID = NEW.HeadCoachID
          AND Role = 'Coach'
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Head coach must have the Coach role';

    END IF;


    -- Exclude the formation being updated.

    IF (
        SELECT COUNT(*)
        FROM TeamFormation
        WHERE SessionID = NEW.SessionID
          AND FormationID <> OLD.FormationID
    ) >= 2 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'A session cannot have more than two teams';

    END IF;


    -- Prevent changing the team or session while
    -- players are assigned to the formation.

    IF NEW.TeamID <> OLD.TeamID
       OR NEW.SessionID <> OLD.SessionID THEN

        IF EXISTS (
            SELECT 1
            FROM PlayerAssignment
            WHERE FormationID = OLD.FormationID
        ) THEN

            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Remove player assignments before changing team or session';

        END IF;

    END IF;

END$$

DELIMITER ;

-- Trigger: Before updating a session
DROP TRIGGER IF EXISTS trg_Session_Update;

DELIMITER $$

CREATE TRIGGER trg_Session_Update
BEFORE UPDATE ON Session
FOR EACH ROW
BEGIN

    IF NEW.SessionDate <> OLD.SessionDate
       OR NEW.SessionStartTime <> OLD.SessionStartTime THEN


        -- Check scheduling conflicts for every
        -- player assigned to this session.

        IF EXISTS (
            SELECT 1
            FROM TeamFormation tf1
            JOIN PlayerAssignment pa1
                ON tf1.FormationID = pa1.FormationID
            JOIN PlayerAssignment pa2
                ON pa1.MemberNo = pa2.MemberNo
            JOIN TeamFormation tf2
                ON pa2.FormationID = tf2.FormationID
            JOIN Session s2
                ON tf2.SessionID = s2.SessionID

            WHERE tf1.SessionID = OLD.SessionID
              AND tf2.SessionID <> OLD.SessionID
              AND s2.SessionDate = NEW.SessionDate
              AND ABS(
                  TIME_TO_SEC(s2.SessionStartTime)
                  - TIME_TO_SEC(NEW.SessionStartTime)
              ) < 10800
        ) THEN

            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'New session time causes a player scheduling conflict';

        END IF;


        -- Verify that all assigned players belong
        -- to their team's location on the new date.

        IF EXISTS (
            SELECT 1
            FROM TeamFormation tf
            JOIN Team t
                ON tf.TeamID = t.TeamID
            JOIN PlayerAssignment pa
                ON tf.FormationID = pa.FormationID

            WHERE tf.SessionID = OLD.SessionID

              AND NOT EXISTS (
                  SELECT 1
                  FROM MemberLocation ml
                  WHERE ml.MemberNo = pa.MemberNo
                    AND ml.LocationID = t.LocationID
                    AND ml.StartDate <= NEW.SessionDate
                    AND (
                        ml.EndDate IS NULL
                        OR ml.EndDate >= NEW.SessionDate
                    )
              )
        ) THEN

            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'New session date invalidates a player location assignment';

        END IF;

    END IF;

    -- Verify financial eligibility of all assigned players
    -- on the new session date.
    IF EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN PlayerAssignment pa
            ON pa.FormationID = tf.FormationID
        WHERE tf.SessionID = OLD.SessionID
          AND NOT IsMemberActive(
              pa.MemberNo, NEW.SessionDate
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'New session date makes a player financially ineligible';

    END IF;


END$$

DELIMITER ;

-- Trigger before updating MemberLocation
DROP TRIGGER IF EXISTS trg_MemberLocation_SessionUpdate;

DELIMITER $$

CREATE TRIGGER trg_MemberLocation_SessionUpdate
BEFORE UPDATE ON MemberLocation
FOR EACH ROW
BEGIN

    IF EXISTS (
        SELECT 1
        FROM PlayerAssignment pa
        JOIN TeamFormation tf
            ON pa.FormationID = tf.FormationID
        JOIN Team t
            ON tf.TeamID = t.TeamID
        JOIN Session s
            ON tf.SessionID = s.SessionID

        WHERE pa.MemberNo = OLD.MemberNo
          AND t.LocationID = OLD.LocationID
          AND s.SessionDate >= OLD.StartDate
          AND (
              OLD.EndDate IS NULL
              OR s.SessionDate <= OLD.EndDate
          )
          AND (
              NEW.MemberNo <> OLD.MemberNo
              OR NEW.LocationID <> OLD.LocationID
              OR s.SessionDate < NEW.StartDate
              OR (
                  NEW.EndDate IS NOT NULL
                  AND s.SessionDate > NEW.EndDate
              )
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Location change invalidates existing player assignments';

    END IF;

END$$

DELIMITER ;

-- Trigger before deleting a member location
DROP TRIGGER IF EXISTS trg_MemberLocation_SessionDelete;

DELIMITER $$

CREATE TRIGGER trg_MemberLocation_SessionDelete
BEFORE DELETE ON MemberLocation
FOR EACH ROW
BEGIN

    IF EXISTS (
        SELECT 1
        FROM PlayerAssignment pa
        JOIN TeamFormation tf
            ON pa.FormationID = tf.FormationID
        JOIN Team t
            ON tf.TeamID = t.TeamID
        JOIN Session s
            ON tf.SessionID = s.SessionID

        WHERE pa.MemberNo = OLD.MemberNo
          AND t.LocationID = OLD.LocationID
          AND s.SessionDate >= OLD.StartDate
          AND (
              OLD.EndDate IS NULL
              OR s.SessionDate <= OLD.EndDate
          )
    ) THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT =
            'Cannot delete location association used by player assignments';

    END IF;

END$$

DELIMITER ;
