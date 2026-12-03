use upc353_2;

DROP TRIGGER IF EXISTS trg_TeamFormation_Insert;

DELIMITER $$
-- a formation can only be created for a scheduled session
-- a formation's score must initially be null
-- the head coach must have Coach role
-- a session can't have more than two team formations
CREATE TRIGGER trg_TeamFormation_Insert
BEFORE INSERT ON TeamFormation
FOR EACH ROW
BEGIN

    -- Formations can only be created for scheduled sessions.
    IF NOT EXISTS (
        SELECT 1
        FROM Session
        WHERE SessionID = NEW.SessionID
          AND Status = 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Formations can only be created for scheduled sessions';

    END IF;


    -- Scores cannot be recorded before a session starts.
    IF NEW.Score IS NOT NULL THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Score must initially be NULL';

    END IF;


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



DROP TRIGGER IF EXISTS trg_TeamFormation_Update;

DELIMITER $$
-- If session is scheduled then details can be modified
-- if session is in progress then only score can be modified
-- if session is completed no modifications can be made
CREATE TRIGGER trg_TeamFormation_Update
BEFORE UPDATE ON TeamFormation
FOR EACH ROW
BEGIN

    DECLARE sessionStatus VARCHAR(20);

    SELECT Status INTO sessionStatus
    FROM Session
    WHERE SessionID = OLD.SessionID;


    -- The identity of a formation cannot be changed.
    IF NEW.FormationID <> OLD.FormationID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'FormationID cannot be changed';
    END IF;


    -- Completed formations represent historical facts.
    IF sessionStatus = 'Completed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A completed team formation cannot be updated';
    END IF;


    -- During InProgress, only the score can be updated.
    IF sessionStatus = 'InProgress' THEN

        IF NEW.TeamID <> OLD.TeamID
           OR NEW.SessionID <> OLD.SessionID
           OR NEW.HeadCoachID <> OLD.HeadCoachID THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Only score can be updated during an in-progress session';

        END IF;

    END IF;


    -- Regular formation modifications are permitted
    -- only during the Scheduled stage.
    IF sessionStatus = 'Scheduled' THEN

        -- Scores cannot be recorded before starting.
        IF NEW.Score IS NOT NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Score cannot be recorded before the session starts';
        END IF;


        -- The destination session must also be Scheduled.
        IF NOT EXISTS (
            SELECT 1
            FROM Session
            WHERE SessionID = NEW.SessionID
              AND Status = 'Scheduled'
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A formation can only belong to a scheduled session';

        END IF;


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


        -- Team or session cannot be changed while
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


        -- A session cannot contain more than two formations.
        -- Exclude the formation currently being updated.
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

    END IF;

END$$

DELIMITER ;



DROP TRIGGER IF EXISTS trg_TeamFormation_Delete;

DELIMITER $$
-- a session can only be deleted only if its scheduled or else no
CREATE TRIGGER trg_TeamFormation_Delete
BEFORE DELETE ON TeamFormation
FOR EACH ROW
BEGIN

    -- Team formations can only be deleted
    -- while their associated session is Scheduled.
    IF EXISTS (
        SELECT 1
        FROM Session
        WHERE SessionID = OLD.SessionID
          AND Status <> 'Scheduled'
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Only scheduled team formations can be deleted';

    END IF;

END$$

DELIMITER ;