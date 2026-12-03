USE upc353_2;

DROP TRIGGER IF EXISTS trg_PlayerAssignment_Insert;
DROP TRIGGER IF EXISTS trg_PlayerAssignment_Update;
DROP TRIGGER IF EXISTS trg_PlayerAssignment_Delete;

DELIMITER $$

-- player assignment can only be updated when session is scheduled or else no
CREATE TRIGGER trg_PlayerAssignment_Insert
BEFORE INSERT ON PlayerAssignment
FOR EACH ROW
BEGIN
    DECLARE v_ErrorMessage VARCHAR(128);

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

        SELECT ErrorSessionNotScheduled INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;

    END IF;

    -- Validate all existing player assignment constraints.
    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        NULL,
        NULL
    );

END$$

CREATE TRIGGER trg_PlayerAssignment_Update
BEFORE UPDATE ON PlayerAssignment
FOR EACH ROW
BEGIN
    DECLARE v_ErrorMessage VARCHAR(128);

    -- The original formation must belong to a scheduled session.
    IF NOT EXISTS (
        SELECT 1
        FROM TeamFormation tf
        JOIN Session s
            ON tf.SessionID = s.SessionID
        WHERE tf.FormationID = OLD.FormationID
          AND s.Status = 'Scheduled'
    ) THEN

        SELECT ErrorUpdateAfterSessionStart INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;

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

        SELECT ErrorSessionNotScheduled INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;

    END IF;

    -- Validate all existing player assignment constraints.
    CALL ValidatePlayerAssignment(
        NEW.FormationID,
        NEW.MemberNo,
        OLD.FormationID,
        OLD.MemberNo
    );

END$$

CREATE TRIGGER trg_PlayerAssignment_Delete
BEFORE DELETE ON PlayerAssignment
FOR EACH ROW
BEGIN
    DECLARE v_ErrorMessage VARCHAR(128);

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

        SELECT ErrorDeleteAfterSessionStart INTO v_ErrorMessage
        FROM PlayerAssignmentConstants;

        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = v_ErrorMessage;

    END IF;

END$$

DELIMITER ;
