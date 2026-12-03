use upc353_2;

DROP TRIGGER IF EXISTS trg_Team_Update;

DELIMITER $$
-- a team can only be updated, if it has no formations linked to inprogress or completed session
-- otherwise, to change a teams location, no team formation must be present that is linked to it
-- in that case, you must delete the team formation first, then try updating the location.
CREATE TRIGGER trg_Team_Update
BEFORE UPDATE ON Team
FOR EACH ROW
BEGIN

    -- The identity of a team cannot be changed.
    IF NEW.TeamID <> OLD.TeamID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'TeamID cannot be changed';
    END IF;


    -- A team associated with an in-progress or completed
    -- session cannot be modified.
    IF EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.TeamID = OLD.TeamID
          AND s.Status IN ('InProgress', 'Completed')
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A team associated with a started session cannot be updated';

    END IF;


    -- A team's location cannot be changed while
    -- any team formation references the team.
    IF NEW.LocationID <> OLD.LocationID THEN

        IF EXISTS (
            SELECT 1
            FROM TeamFormation
            WHERE TeamID = OLD.TeamID
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Remove all team formations before changing team location';

        END IF;

    END IF;

END$$

DELIMITER ;


DROP TRIGGER IF EXISTS trg_Team_Delete;

DELIMITER $$
-- a team can't be deleted if its linked to any session that is in progress or completed
CREATE TRIGGER trg_Team_Delete
BEFORE DELETE ON Team
FOR EACH ROW
BEGIN

    -- A team associated with an in-progress or completed
    -- session cannot be deleted because it represents
    -- historical information.
    IF EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.TeamID = OLD.TeamID
          AND s.Status IN ('InProgress', 'Completed')
    ) THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A team associated with a started session cannot be deleted';

    END IF;

END$$

DELIMITER ;