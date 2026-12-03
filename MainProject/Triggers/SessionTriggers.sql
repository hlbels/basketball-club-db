USE upc353_2;

DROP TRIGGER IF EXISTS trg_Session_Insert;
DROP TRIGGER IF EXISTS trg_Session_Update;
DROP TRIGGER IF EXISTS trg_Session_Delete;

DELIMITER $$

-- ========================================================================
-- a session must start in scheduled
-- a session can't be inserted in the past
CREATE TRIGGER trg_Session_Insert
BEFORE INSERT ON Session
FOR EACH ROW
BEGIN

	CALL ValidateSessionInsert(
		NEW.Status,
		NEW.SessionDate,
		NEW.SessionStartTime
	);

END$$

-- ========================================================================
-- this will only allow updates, when session is in scheduled
-- updating from scheduled to progress will trigger all validity checks,
-- like location consistency, financial eligibility, gender, scheduling etc
CREATE TRIGGER trg_Session_Update
BEFORE UPDATE ON Session
FOR EACH ROW
BEGIN

	-- Validate the status lifecycle and immutable fields.
	CALL ValidateSessionTransition(
		OLD.SessionID, NEW.SessionID,
		OLD.Status, NEW.Status,
		OLD.SessionDate, NEW.SessionDate,
		OLD.SessionStartTime, NEW.SessionStartTime,
		OLD.SessionType, NEW.SessionType,
		OLD.Address, NEW.Address
	);

	-- Completing a session requires both scores.
	IF OLD.Status = 'InProgress' THEN
		CALL ValidateSessionCompletion(OLD.SessionID);
	END IF;

	-- A rescheduled session cannot move to the past.
	IF NEW.SessionDate <> OLD.SessionDate
	   OR NEW.SessionStartTime <> OLD.SessionStartTime THEN
		CALL ValidateSessionNotInPast(
			NEW.SessionDate,
			NEW.SessionStartTime
		);
	END IF;

	-- Starting a session requires all preparations to be complete.
	IF OLD.Status = 'Scheduled'
	   AND NEW.Status = 'InProgress' THEN
		CALL ValidateSessionReadyToStart(
			OLD.SessionID,
			NEW.SessionDate,
			NEW.SessionStartTime
		);
	END IF;

	-- Revalidate player assignments when rescheduling
	-- or transitioning to InProgress.
	IF NEW.SessionDate <> OLD.SessionDate
	   OR NEW.SessionStartTime <> OLD.SessionStartTime
	   OR (
		   OLD.Status = 'Scheduled'
		   AND NEW.Status = 'InProgress'
	   ) THEN
		CALL ValidateSessionPlayerAssignments(
			OLD.SessionID,
			NEW.SessionDate,
			NEW.SessionStartTime
		);
	END IF;

END$$

-- ========================================================================
-- a session can only be deleted when it is in scheduled
-- deleting it will lead to deletion of team formation and player assignment
CREATE TRIGGER trg_Session_Delete
BEFORE DELETE ON Session
FOR EACH ROW
BEGIN

	CALL ValidateSessionDelete(OLD.Status);

END$$

DELIMITER ;
