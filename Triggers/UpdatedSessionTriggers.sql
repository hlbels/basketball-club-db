use upc353_2;
-- ========================================================================
-- trigger before session insert
DROP TRIGGER IF EXISTS trg_Session_Insert;
DELIMITER $$
-- a session must start in scheduled
-- a session can't be inserted in the past
CREATE TRIGGER trg_Session_Insert
BEFORE INSERT ON Session
FOR EACH ROW
BEGIN

    -- Every new session must start in Scheduled.
    IF NEW.Status <> 'Scheduled' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A new session must have Scheduled status';
    END IF;

    -- A session cannot be scheduled in the past.
    IF TIMESTAMP(NEW.SessionDate, NEW.SessionStartTime)
        < NOW() THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A session cannot be scheduled in the past';
    END IF;

END$$
DELIMITER ;



-- ========================================================================
-- trigger before updating session
-- this will only allow updates, when trigger is in scheduled
-- updating from scheduled to progress will trigger all validitiy checks, like location consistency, financial eligibility, gender, scheduling etc
DROP TRIGGER IF EXISTS trg_Session_Update;
DELIMITER $$

CREATE TRIGGER trg_Session_Update
BEFORE UPDATE ON Session
FOR EACH ROW
BEGIN

    -- CONSTRAINT 1:
    -- The identity of a session cannot be changed.

    IF NEW.SessionID <> OLD.SessionID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'SessionID cannot be changed';
    END IF;


    -- CONSTRAINT 2:
    -- Completed sessions are historical facts
    -- and cannot be modified.

    IF OLD.Status = 'Completed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A completed session cannot be updated';
    END IF;


    -- CONSTRAINT 3:
    -- Once in progress, only the transition
    -- to Completed is permitted.
    -- can't change session date
    -- can't change session start time
    -- can't change session type
    -- also address can't be changed
    IF OLD.Status = 'InProgress' THEN

        IF NEW.Status <> 'Completed'
           OR NEW.SessionDate <> OLD.SessionDate
           OR NEW.SessionStartTime <> OLD.SessionStartTime
           OR NEW.SessionType <> OLD.SessionType
           OR NOT (BINARY NEW.Address <=> BINARY OLD.Address) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'An in-progress session can only be completed';

        END IF;

        -- Both formations must have a recorded score.
        -- making sure all formations have a score.
        IF EXISTS (
            SELECT 1
            FROM TeamFormation
            WHERE SessionID = OLD.SessionID
              AND Score IS NULL
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Both teams must have a score before completion';

        END IF;

    END IF;


    -- CONSTRAINT 4:
    -- A Scheduled session cannot skip InProgress.

    IF OLD.Status = 'Scheduled'
       AND NEW.Status NOT IN ('Scheduled', 'InProgress') THEN

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'A scheduled session must transition to InProgress first';

    END IF;


    -- CONSTRAINT 5:
    -- Validate a change to the scheduled date or time.

    IF NEW.SessionDate <> OLD.SessionDate
       OR NEW.SessionStartTime <> OLD.SessionStartTime THEN

        -- The new date and time cannot be in the past.

        IF TIMESTAMP(NEW.SessionDate, NEW.SessionStartTime)
           < NOW() THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A session cannot be rescheduled to the past';

        END IF;

    END IF;


    -- CONSTRAINT 6:
    -- A session can enter InProgress only when
    -- all necessary preparations are complete.
    -- for all necessary preparations to be complete,
    -- two formations must be assigned to it,
    -- both formations must have all roles filled, like PG, PF, coach

    IF OLD.Status = 'Scheduled'
       AND NEW.Status = 'InProgress' THEN

        -- A session cannot start more than one hour early.

        IF NOW() < DATE_SUB(
            TIMESTAMP(NEW.SessionDate, NEW.SessionStartTime),
            INTERVAL 1 HOUR
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A session cannot start more than one hour early';

        END IF;


        -- Exactly two team formations must exist.

        IF (
            SELECT COUNT(*)
            FROM TeamFormation
            WHERE SessionID = OLD.SessionID
        ) <> 2 THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A session must have exactly two team formations';

        END IF;


        -- Both formations must have a valid head coach.

        IF EXISTS (
            SELECT 1
            FROM TeamFormation tf
            JOIN Personnel p
                ON tf.HeadCoachID = p.PersonID
            WHERE tf.SessionID = OLD.SessionID
              AND p.Role <> 'Coach'
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Both formations must have a valid head coach';

        END IF;


        -- Every formation must have all five
        -- basketball positions occupied.

        IF EXISTS (
            SELECT 1
            FROM TeamFormation tf
            WHERE tf.SessionID = OLD.SessionID
              AND (
                  SELECT COUNT(DISTINCT pa.Position)
                  FROM PlayerAssignment pa
                  WHERE pa.FormationID = tf.FormationID
              ) <> 5
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'All five positions must be filled in both formations';

        END IF;


        -- Revalidate gender consistency in both formations.

        IF EXISTS (
            SELECT tf.FormationID
            FROM TeamFormation tf
            JOIN PlayerAssignment pa
                ON tf.FormationID = pa.FormationID
            JOIN ClubMember cm
                ON pa.MemberNo = cm.MemberNo
            WHERE tf.SessionID = OLD.SessionID
            GROUP BY tf.FormationID
            HAVING COUNT(DISTINCT cm.Gender) > 1
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A formation cannot contain players of mixed genders';

        END IF;

    END IF;


    -- CONSTRAINT 7:
    -- Revalidate all player assignments when rescheduling
    -- or transitioning to InProgress.

    IF NEW.SessionDate <> OLD.SessionDate
       OR NEW.SessionStartTime <> OLD.SessionStartTime
       OR (
           OLD.Status = 'Scheduled'
           AND NEW.Status = 'InProgress'
       ) THEN

        -- Check scheduling conflicts.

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
              AND pa1.FormationID <> pa2.FormationID
              AND (
                  tf2.SessionID = OLD.SessionID
                  OR (
                      s2.SessionDate = NEW.SessionDate
                      AND ABS(
                          TIME_TO_SEC(s2.SessionStartTime)
                          - TIME_TO_SEC(NEW.SessionStartTime)
                      ) < 10800
                  )
              )
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'Session causes a player scheduling conflict';

        END IF;


        -- Check location consistency.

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
                    'Session date invalidates a player location assignment';

        END IF;


        -- Check financial eligibility.

        IF EXISTS (
            SELECT 1
            FROM TeamFormation tf
            JOIN PlayerAssignment pa
                ON tf.FormationID = pa.FormationID
            WHERE tf.SessionID = OLD.SessionID
              AND NOT IsMemberActive(
                  pa.MemberNo, NEW.SessionDate
              )
        ) THEN

            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT =
                    'A player is financially ineligible for the session';

        END IF;

    END IF;

END$$

DELIMITER ;


-- ========================================================================
-- a trigger to make sure invalid deletions are not made on session
-- a session can only be deleted only when it is in scheduled
-- deleting it will lead to deletion of team formation and player assignment
DROP TRIGGER IF EXISTS trg_Session_Delete;

DELIMITER $$

CREATE TRIGGER trg_Session_Delete
BEFORE DELETE ON Session
FOR EACH ROW
BEGIN

    -- Only scheduled sessions can be deleted.
    -- In-progress and completed sessions must be preserved.
    IF OLD.Status <> 'Scheduled' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT =
                'Only scheduled sessions can be deleted';
    END IF;

END$$

DELIMITER ;


