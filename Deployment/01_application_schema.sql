-- Apply to the existing team schema before opening the app.
USE upc353_2;

-- Historical links from the original schema represent the primary guardian.
SET @guardian_ddl = IF(
    EXISTS (SELECT 1 FROM information_schema.COLUMNS
            WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'MemberFamily' AND COLUMN_NAME = 'GuardianRole'),
    'DO 0',
    'ALTER TABLE MemberFamily ADD COLUMN GuardianRole ENUM(''Primary'',''Secondary'') NOT NULL DEFAULT ''Primary'''
);
PREPARE guardian_migration FROM @guardian_ddl;
EXECUTE guardian_migration;
DEALLOCATE PREPARE guardian_migration;

CREATE TABLE IF NOT EXISTS EmailLog (
    EmailID BIGINT AUTO_INCREMENT PRIMARY KEY,
    SessionID INT NOT NULL,
    MemberNo INT NOT NULL,
    GeneratedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    SenderLocation VARCHAR(80) NOT NULL,
    Receiver VARCHAR(100) NOT NULL,
    Subject VARCHAR(255) NOT NULL,
    BodyPreview VARCHAR(100) NOT NULL,
    DeliveryStatus ENUM('Preview','Sending','Submitted','Failed') NOT NULL,
    UNIQUE KEY uq_email_session_member (SessionID, MemberNo)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE OR REPLACE VIEW v_PaymentSummary AS
SELECT total.MemberNo, total.MembershipYear, total.Installments, total.TotalPaid,
       GetRequiredMembershipFee(total.MemberNo, total.MembershipYear) AS RequiredFee,
       GREATEST(total.TotalPaid - GetRequiredMembershipFee(total.MemberNo, total.MembershipYear), 0) AS Donation
FROM (
    SELECT MemberNo, MembershipYear, COUNT(*) AS Installments, SUM(Amount) AS TotalPaid
    FROM Payment GROUP BY MemberNo, MembershipYear
) total;

CREATE OR REPLACE VIEW v_MeasurementsDue AS
SELECT c.MemberNo, p.FirstName, p.LastName, MAX(m.MeasureDate) AS LastMeasurement
FROM ClubMember c JOIN Person p USING(PersonID)
LEFT JOIN MemberMeasurement m ON m.MemberNo = c.MemberNo AND m.MeasureDate <= CURDATE()
GROUP BY c.MemberNo, p.FirstName, p.LastName
HAVING MAX(m.MeasureDate) IS NULL OR MAX(m.MeasureDate) <= DATE_SUB(CURDATE(), INTERVAL 1 YEAR);

CREATE OR REPLACE VIEW v_NBAPerformance AS
SELECT np.GameID, np.MemberNo, ng.GameDate, ng.GameLocation, np.TeamPlayedFor,
       CASE np.TeamPlayedFor WHEN ng.TeamOne THEN ng.TeamTwo WHEN ng.TeamTwo THEN ng.TeamOne END AS Opponent,
       np.PlayerScore, np.PerformanceDetails, ng.TeamOne, ng.TeamOneScore, ng.TeamTwo, ng.TeamTwoScore
FROM NBAPlay np JOIN NBAGame ng USING(GameID);

DROP TRIGGER IF EXISTS trg_cbcs_guardian_insert;
DROP TRIGGER IF EXISTS trg_cbcs_guardian_update;
DROP TRIGGER IF EXISTS trg_cbcs_nba_player_insert;
DROP TRIGGER IF EXISTS trg_cbcs_nba_player_update;
DROP TRIGGER IF EXISTS trg_cbcs_nba_game_update;
DELIMITER $$
CREATE TRIGGER trg_cbcs_guardian_insert BEFORE INSERT ON MemberFamily FOR EACH ROW
BEGIN
    IF NEW.GuardianRole = 'Primary' AND EXISTS (
        SELECT 1 FROM MemberFamily f WHERE f.MemberNo = NEW.MemberNo AND f.GuardianRole = 'Primary'
          AND f.StartDate <= COALESCE(NEW.EndDate, '9999-12-31')
          AND COALESCE(f.EndDate, '9999-12-31') >= NEW.StartDate
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A member already has a primary guardian during this period.';
    END IF;
END$$
CREATE TRIGGER trg_cbcs_guardian_update BEFORE UPDATE ON MemberFamily FOR EACH ROW
BEGIN
    IF NEW.GuardianRole = 'Primary' AND EXISTS (
        SELECT 1 FROM MemberFamily f WHERE f.MemberNo = NEW.MemberNo AND f.GuardianRole = 'Primary'
          AND f.MemberFamilyID <> OLD.MemberFamilyID
          AND f.StartDate <= COALESCE(NEW.EndDate, '9999-12-31')
          AND COALESCE(f.EndDate, '9999-12-31') >= NEW.StartDate
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'A member already has a primary guardian during this period.';
    END IF;
END$$
CREATE TRIGGER trg_cbcs_nba_player_insert BEFORE INSERT ON NBAPlay FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM NBAGame g WHERE g.GameID = NEW.GameID
        AND (NEW.TeamPlayedFor = g.TeamOne AND NEW.PlayerScore <= g.TeamOneScore
          OR NEW.TeamPlayedFor = g.TeamTwo AND NEW.PlayerScore <= g.TeamTwoScore)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Choose a participating NBA team and a score within its total.';
    END IF;
END$$
CREATE TRIGGER trg_cbcs_nba_player_update BEFORE UPDATE ON NBAPlay FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM NBAGame g WHERE g.GameID = NEW.GameID
        AND (NEW.TeamPlayedFor = g.TeamOne AND NEW.PlayerScore <= g.TeamOneScore
          OR NEW.TeamPlayedFor = g.TeamTwo AND NEW.PlayerScore <= g.TeamTwoScore)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Choose a participating NBA team and a score within its total.';
    END IF;
END$$
CREATE TRIGGER trg_cbcs_nba_game_update BEFORE UPDATE ON NBAGame FOR EACH ROW
BEGIN
    IF EXISTS (SELECT 1 FROM NBAPlay np WHERE np.GameID = OLD.GameID
        AND NOT (np.TeamPlayedFor = NEW.TeamOne AND np.PlayerScore <= NEW.TeamOneScore
              OR np.TeamPlayedFor = NEW.TeamTwo AND np.PlayerScore <= NEW.TeamTwoScore)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'The new game details conflict with existing player scores or teams.';
    END IF;
END$$
DELIMITER ;
