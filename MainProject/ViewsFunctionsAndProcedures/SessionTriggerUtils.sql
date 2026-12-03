use upc353_2;
-- Central, database-wide constants for session triggers (one row, no base table).
-- MinimumSessionTimeDifference is measured in seconds.
-- MaximumEarlyStartMinutes is measured in minutes.
CREATE OR REPLACE VIEW SessionConstants AS
SELECT
	10800 AS MinimumSessionTimeDifference,
	60 AS MaximumEarlyStartMinutes,
	'A new session must have Scheduled status' AS ErrorNewNotScheduled,
	'A session cannot be scheduled in the past' AS ErrorScheduledInPast,
	'SessionID cannot be changed' AS ErrorIdChanged,
	'A completed session cannot be updated' AS ErrorCompletedUpdate,
	'An in-progress session can only be completed' AS ErrorInProgressUpdate,
	'Both teams must have a score before completion' AS ErrorMissingScore,
	'A scheduled session must transition to InProgress first' AS ErrorSkipInProgress,
	'A session cannot be rescheduled to the past' AS ErrorRescheduledInPast,
	'A session cannot start more than one hour early' AS ErrorStartTooEarly,
	'A session must have exactly two team formations' AS ErrorFormationCount,
	'Both formations must have a valid head coach' AS ErrorInvalidHeadCoach,
	'All five positions must be filled in both formations' AS ErrorPositionsUnfilled,
	'A formation cannot contain players of mixed genders' AS ErrorMixedGender,
	'Session causes a player scheduling conflict' AS ErrorSchedulingConflict,
	'Session date invalidates a player location assignment' AS ErrorPlayerLocation,
	'A player is financially ineligible for the session' AS ErrorPlayerInactive,
	'Only scheduled sessions can be deleted' AS ErrorDeleteNotScheduled;


DROP PROCEDURE IF EXISTS ValidateSessionInsert;
DROP PROCEDURE IF EXISTS ValidateSessionTransition;
DROP PROCEDURE IF EXISTS ValidateSessionCompletion;
DROP PROCEDURE IF EXISTS ValidateSessionNotInPast;
DROP PROCEDURE IF EXISTS ValidateSessionStartTime;
DROP PROCEDURE IF EXISTS ValidateSessionFormations;
DROP PROCEDURE IF EXISTS ValidateSessionGender;
DROP PROCEDURE IF EXISTS ValidateSessionSchedulingConflicts;
DROP PROCEDURE IF EXISTS ValidateSessionPlayerLocations;
DROP PROCEDURE IF EXISTS ValidateSessionPlayerActivity;
DROP PROCEDURE IF EXISTS ValidateSessionReadyToStart;
DROP PROCEDURE IF EXISTS ValidateSessionPlayerAssignments;
DROP PROCEDURE IF EXISTS ValidateSessionDelete;



DELIMITER $$

-- A new session must start in Scheduled and cannot be in the past.
CREATE PROCEDURE ValidateSessionInsert(
	IN p_Status VARCHAR(20),
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF p_Status <> 'Scheduled' THEN
		SELECT ErrorNewNotScheduled INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF TIMESTAMP(p_SessionDate, p_SessionTime) < NOW() THEN
		SELECT ErrorScheduledInPast INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

/*
Validate the status lifecycle of a session:
- SessionID cannot change
- Completed sessions are immutable
- InProgress can only move to Completed, without changing date, time, type or address
- Scheduled cannot skip InProgress
*/
CREATE PROCEDURE ValidateSessionTransition(
	IN p_OldSessionID INT,
	IN p_NewSessionID INT,
	IN p_OldStatus VARCHAR(20),
	IN p_NewStatus VARCHAR(20),
	IN p_OldSessionDate DATE,
	IN p_NewSessionDate DATE,
	IN p_OldSessionTime TIME,
	IN p_NewSessionTime TIME,
	IN p_OldSessionType VARCHAR(20),
	IN p_NewSessionType VARCHAR(20),
	IN p_OldAddress VARCHAR(255),
	IN p_NewAddress VARCHAR(255)
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF p_NewSessionID <> p_OldSessionID THEN
		SELECT ErrorIdChanged INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF p_OldStatus = 'Completed' THEN
		SELECT ErrorCompletedUpdate INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF p_OldStatus = 'InProgress'
	   AND (
		   p_NewStatus <> 'Completed'
		   OR p_NewSessionDate <> p_OldSessionDate
		   OR p_NewSessionTime <> p_OldSessionTime
		   OR p_NewSessionType <> p_OldSessionType
		   OR NOT (BINARY p_NewAddress <=> BINARY p_OldAddress)
	   ) THEN
		SELECT ErrorInProgressUpdate INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF p_OldStatus = 'Scheduled'
	   AND p_NewStatus NOT IN ('Scheduled', 'InProgress') THEN
		SELECT ErrorSkipInProgress INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- Both formations must have a recorded score before completion.
CREATE PROCEDURE ValidateSessionCompletion(
	IN p_SessionID INT
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF EXISTS (
		SELECT 1
		FROM TeamFormation
		WHERE SessionID = p_SessionID
		  AND Score IS NULL
	) THEN
		SELECT ErrorMissingScore INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- A session cannot be rescheduled to the past.
CREATE PROCEDURE ValidateSessionNotInPast(
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF TIMESTAMP(p_SessionDate, p_SessionTime) < NOW() THEN
		SELECT ErrorRescheduledInPast INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- A session cannot start more than one hour early.
CREATE PROCEDURE ValidateSessionStartTime(
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	DECLARE v_MaximumEarlyStart INT;
	DECLARE v_ErrorMessage VARCHAR(128);

	SELECT MaximumEarlyStartMinutes INTO v_MaximumEarlyStart
	FROM SessionConstants;

	IF NOW() < DATE_SUB(
		TIMESTAMP(p_SessionDate, p_SessionTime),
		INTERVAL v_MaximumEarlyStart MINUTE
	) THEN
		SELECT ErrorStartTooEarly INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

/*
A session must have exactly two formations, each with a valid head coach
and all five basketball positions filled.
*/
CREATE PROCEDURE ValidateSessionFormations(
	IN p_SessionID INT
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF (
		SELECT COUNT(*)
		FROM TeamFormation
		WHERE SessionID = p_SessionID
	) <> 2 THEN
		SELECT ErrorFormationCount INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF EXISTS (
		SELECT 1
		FROM TeamFormation tf
		JOIN Personnel p ON tf.HeadCoachID = p.PersonID
		WHERE tf.SessionID = p_SessionID
		  AND p.Role <> 'Coach'
	) THEN
		SELECT ErrorInvalidHeadCoach INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;

	IF EXISTS (
		SELECT 1
		FROM TeamFormation tf
		WHERE tf.SessionID = p_SessionID
		  AND (
			  SELECT COUNT(DISTINCT pa.Position)
			  FROM PlayerAssignment pa
			  WHERE pa.FormationID = tf.FormationID
		  ) <> 5
	) THEN
		SELECT ErrorPositionsUnfilled INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- No formation in the session may contain players of mixed genders.
CREATE PROCEDURE ValidateSessionGender(
	IN p_SessionID INT
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF EXISTS (
		SELECT tf.FormationID
		FROM TeamFormation tf
		JOIN PlayerAssignment pa ON tf.FormationID = pa.FormationID
		JOIN ClubMember cm ON pa.MemberNo = cm.MemberNo
		WHERE tf.SessionID = p_SessionID
		GROUP BY tf.FormationID
		HAVING COUNT(DISTINCT cm.Gender) > 1
	) THEN
		SELECT ErrorMixedGender INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

/*
No player of this session may be in both formations of the session,
nor in another session within the minimum time difference.
*/
CREATE PROCEDURE ValidateSessionSchedulingConflicts(
	IN p_SessionID INT,
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	DECLARE v_MinimumTimeDifference INT;
	DECLARE v_ErrorMessage VARCHAR(128);

	SELECT MinimumSessionTimeDifference INTO v_MinimumTimeDifference
	FROM SessionConstants;

	IF EXISTS (
		SELECT 1
		FROM TeamFormation tf1
		JOIN PlayerAssignment pa1 ON tf1.FormationID = pa1.FormationID
		JOIN PlayerAssignment pa2 ON pa1.MemberNo = pa2.MemberNo
		JOIN TeamFormation tf2 ON pa2.FormationID = tf2.FormationID
		JOIN Session s2 ON tf2.SessionID = s2.SessionID
		WHERE tf1.SessionID = p_SessionID
		  AND pa1.FormationID <> pa2.FormationID
		  AND (
			  tf2.SessionID = p_SessionID
			  OR (
				  s2.SessionDate = p_SessionDate
				  AND ABS(
					  TIME_TO_SEC(s2.SessionStartTime)
					  - TIME_TO_SEC(p_SessionTime)
				  ) < v_MinimumTimeDifference
			  )
		  )
	) THEN
		SELECT ErrorSchedulingConflict INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- Every assigned player must belong to the team's location on the session date.
CREATE PROCEDURE ValidateSessionPlayerLocations(
	IN p_SessionID INT,
	IN p_SessionDate DATE
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF EXISTS (
		SELECT 1
		FROM TeamFormation tf
		JOIN Team t ON tf.TeamID = t.TeamID
		JOIN PlayerAssignment pa ON tf.FormationID = pa.FormationID
		WHERE tf.SessionID = p_SessionID
		  AND NOT EXISTS (
			  SELECT 1
			  FROM MemberLocation ml
			  WHERE ml.MemberNo = pa.MemberNo
				AND ml.LocationID = t.LocationID
				AND ml.StartDate <= p_SessionDate
				AND (ml.EndDate IS NULL OR ml.EndDate >= p_SessionDate)
		  )
	) THEN
		SELECT ErrorPlayerLocation INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- Every assigned player must be financially eligible on the session date.
CREATE PROCEDURE ValidateSessionPlayerActivity(
	IN p_SessionID INT,
	IN p_SessionDate DATE
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF EXISTS (
		SELECT 1
		FROM TeamFormation tf
		JOIN PlayerAssignment pa ON tf.FormationID = pa.FormationID
		WHERE tf.SessionID = p_SessionID
		  AND NOT IsMemberActive(pa.MemberNo, p_SessionDate)
	) THEN
		SELECT ErrorPlayerInactive INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

-- Combined procedure: all preparations required before a session can start.
CREATE PROCEDURE ValidateSessionReadyToStart(
	IN p_SessionID INT,
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	CALL ValidateSessionStartTime(p_SessionDate, p_SessionTime);
	CALL ValidateSessionFormations(p_SessionID);
	CALL ValidateSessionGender(p_SessionID);
END$$

-- Combined procedure: revalidate all player assignments of a session.
CREATE PROCEDURE ValidateSessionPlayerAssignments(
	IN p_SessionID INT,
	IN p_SessionDate DATE,
	IN p_SessionTime TIME
)
BEGIN
	CALL ValidateSessionSchedulingConflicts(
		p_SessionID, p_SessionDate, p_SessionTime
	);
	CALL ValidateSessionPlayerLocations(p_SessionID, p_SessionDate);
	CALL ValidateSessionPlayerActivity(p_SessionID, p_SessionDate);
END$$

-- Only scheduled sessions can be deleted.
CREATE PROCEDURE ValidateSessionDelete(
	IN p_Status VARCHAR(20)
)
BEGIN
	DECLARE v_ErrorMessage VARCHAR(128);

	IF p_Status <> 'Scheduled' THEN
		SELECT ErrorDeleteNotScheduled INTO v_ErrorMessage
		FROM SessionConstants;

		SIGNAL SQLSTATE '45000'
			SET MESSAGE_TEXT = v_ErrorMessage;
	END IF;
END$$

DELIMITER ;
