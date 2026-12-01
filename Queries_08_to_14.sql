USE cbcs;

-- Q8. All minors tied for the tallest current measurement (brief: ages 6–16).
WITH Minors AS (
    SELECT l.Name AS LocationName, p.FirstName, p.LastName, mm.Height,
           TIMESTAMPDIFF(YEAR, p.DOB, CURDATE()) AS Age
    FROM ClubMember AS cm
    JOIN Person AS p ON p.PersonID = cm.PersonID
    JOIN MemberLocation AS ml ON ml.MemberNo = cm.MemberNo
    JOIN Location AS l ON l.LocationID = ml.LocationID
    JOIN MemberMeasurement AS mm ON mm.MemberNo = cm.MemberNo
    WHERE ml.StartDate <= CURDATE()
      AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
      AND TIMESTAMPDIFF(YEAR, p.DOB, CURDATE()) BETWEEN 6 AND 16
      AND mm.MeasureDate = (
          SELECT MAX(m.MeasureDate)
          FROM MemberMeasurement AS m
          WHERE m.MemberNo = cm.MemberNo AND m.MeasureDate <= CURDATE()
      )
)
SELECT LocationName, FirstName, LastName, Height, Age
FROM Minors
WHERE Height = (SELECT MAX(Height) FROM Minors)
ORDER BY Age, LocationName, FirstName, LastName;

-- Q9. Members without basketball as a hobby, including members with no hobbies.
SELECT p.FirstName, p.LastName, l.Name AS LocationName
FROM ClubMember AS cm
JOIN Person AS p ON p.PersonID = cm.PersonID
JOIN MemberLocation AS ml ON ml.MemberNo = cm.MemberNo
JOIN Location AS l ON l.LocationID = ml.LocationID
WHERE ml.StartDate <= CURDATE()
  AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
  AND NOT EXISTS (
      SELECT 1
      FROM MemberHobby AS mh
      JOIN Hobby AS h ON h.HobbyID = mh.HobbyID
      WHERE mh.MemberNo = cm.MemberNo AND h.Name = 'Basketball'
  )
ORDER BY LocationName, p.FirstName, p.LastName;

-- Q10. Locations with more female members than male members across all ages.
SELECT l.Name AS LocationName,
       COUNT(DISTINCT CASE WHEN cm.Gender = 'Female' THEN cm.MemberNo END) AS GirlsCount,
       COUNT(DISTINCT CASE WHEN cm.Gender = 'Male' THEN cm.MemberNo END) AS BoysCount
FROM Location AS l
JOIN MemberLocation AS ml ON ml.LocationID = l.LocationID
JOIN ClubMember AS cm ON cm.MemberNo = ml.MemberNo
WHERE ml.StartDate <= CURDATE()
  AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
GROUP BY l.LocationID, l.Name
HAVING GirlsCount > BoysCount
ORDER BY GirlsCount, LocationName;

-- Q11. Current locations with five or more distinct NBA winners.
WITH NBAStats AS (
    SELECT np.MemberNo, COUNT(*) AS NBAGamesPlayed,
           SUM(CASE
               WHEN (np.TeamPlayedFor = ng.TeamOne AND ng.TeamOneScore > ng.TeamTwoScore)
                 OR (np.TeamPlayedFor = ng.TeamTwo AND ng.TeamTwoScore > ng.TeamOneScore)
               THEN 1 ELSE 0
           END) AS NBAGamesWon
    FROM NBAPlay AS np
    JOIN NBAGame AS ng ON ng.GameID = np.GameID
    GROUP BY np.MemberNo
),
LocationWinners AS (
    SELECT DISTINCT ml.LocationID, ns.MemberNo, ns.NBAGamesPlayed, ns.NBAGamesWon
    FROM NBAStats AS ns
    JOIN MemberLocation AS ml ON ml.MemberNo = ns.MemberNo
    WHERE ns.NBAGamesWon > 0
      AND ml.StartDate <= CURDATE()
      AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
),
QualifyingLocations AS (
    SELECT LocationID
    FROM LocationWinners
    GROUP BY LocationID
    HAVING COUNT(*) >= 5
)
SELECT l.Name AS LocationName, p.FirstName, p.LastName, lw.NBAGamesPlayed, lw.NBAGamesWon
FROM LocationWinners AS lw
JOIN QualifyingLocations AS ql ON ql.LocationID = lw.LocationID
JOIN Location AS l ON l.LocationID = lw.LocationID
JOIN ClubMember AS cm ON cm.MemberNo = lw.MemberNo
JOIN Person AS p ON p.PersonID = cm.PersonID
ORDER BY lw.NBAGamesWon DESC, LocationName, p.FirstName, p.LastName;

-- Q12. Family members with a current location and no current child association.
SELECT p.FirstName, p.LastName, p.PhoneNumber, l.Name AS LocationName
FROM FamilyMember AS fm
JOIN Person AS p ON p.PersonID = fm.PersonID
JOIN FamilyLocation AS fl ON fl.PersonID = fm.PersonID
JOIN Location AS l ON l.LocationID = fl.LocationID
WHERE fl.StartDate <= CURDATE()
  AND (fl.EndDate IS NULL OR fl.EndDate >= CURDATE())
  AND NOT EXISTS (
      SELECT 1
      FROM MemberFamily AS mf
      WHERE mf.FamilyPersonID = fm.PersonID
        AND mf.StartDate <= CURDATE()
        AND (mf.EndDate IS NULL OR mf.EndDate >= CURDATE())
  )
ORDER BY LocationName, p.FirstName, p.LastName;

-- Q13. One row per location period. Replace the demo ID to inspect another member.
SET @report_member_no = 91001;

WITH ClubSessions AS (
    SELECT ml.MemberLocationID,
           COUNT(DISTINCT CASE WHEN s.SessionType = 'Game' THEN s.SessionID END) AS ClubGames,
           COUNT(DISTINCT CASE WHEN s.SessionType = 'Training' THEN s.SessionID END) AS TrainingSessions
    FROM MemberLocation AS ml
    JOIN PlayerAssignment AS pa ON pa.MemberNo = ml.MemberNo
    JOIN TeamFormation AS tf ON tf.FormationID = pa.FormationID
    JOIN Team AS t ON t.TeamID = tf.TeamID AND t.LocationID = ml.LocationID
    JOIN `Session` AS s ON s.SessionID = tf.SessionID
    WHERE ml.MemberNo = @report_member_no
      AND s.Status = 'Completed'
      AND s.SessionDate >= ml.StartDate
      AND (ml.EndDate IS NULL OR s.SessionDate <= ml.EndDate)
    GROUP BY ml.MemberLocationID
),
NBAStats AS (
    SELECT np.MemberNo, COUNT(*) AS NBAGamesPlayed,
           SUM(CASE
               WHEN (np.TeamPlayedFor = ng.TeamOne AND ng.TeamOneScore > ng.TeamTwoScore)
                 OR (np.TeamPlayedFor = ng.TeamTwo AND ng.TeamTwoScore > ng.TeamOneScore)
               THEN 1 ELSE 0
           END) AS NBAGamesWon
    FROM NBAPlay AS np
    JOIN NBAGame AS ng ON ng.GameID = np.GameID
    WHERE np.MemberNo = @report_member_no
    GROUP BY np.MemberNo
)
SELECT p.FirstName, p.LastName, l.Name AS LocationName, ml.StartDate, ml.EndDate,
       COALESCE(cs.ClubGames, 0) AS ClubGames,
       COALESCE(cs.TrainingSessions, 0) AS TrainingSessions,
       COALESCE(ns.NBAGamesPlayed, 0) AS NBAGamesPlayed,
       COALESCE(ns.NBAGamesWon, 0) AS NBAGamesWon,
       ms.Status AS CurrentStatus
FROM ClubMember AS cm
JOIN Person AS p ON p.PersonID = cm.PersonID
JOIN MemberLocation AS ml ON ml.MemberNo = cm.MemberNo
JOIN Location AS l ON l.LocationID = ml.LocationID
JOIN v_MemberStatus AS ms ON ms.MemberNo = cm.MemberNo
LEFT JOIN ClubSessions AS cs ON cs.MemberLocationID = ml.MemberLocationID
LEFT JOIN NBAStats AS ns ON ns.MemberNo = cm.MemberNo
WHERE cm.MemberNo = @report_member_no
ORDER BY ml.StartDate, ml.MemberLocationID;

-- Q14. NBA participants, including those with zero wins.
WITH NBAStats AS (
    SELECT np.MemberNo, COUNT(*) AS NBAGamesPlayed,
           SUM(CASE
               WHEN (np.TeamPlayedFor = ng.TeamOne AND ng.TeamOneScore > ng.TeamTwoScore)
                 OR (np.TeamPlayedFor = ng.TeamTwo AND ng.TeamTwoScore > ng.TeamOneScore)
               THEN 1 ELSE 0
           END) AS NBAGamesWon
    FROM NBAPlay AS np
    JOIN NBAGame AS ng ON ng.GameID = np.GameID
    GROUP BY np.MemberNo
)
SELECT p.FirstName, p.LastName, mm.Height,
       TIMESTAMPDIFF(YEAR, p.DOB, CURDATE()) AS Age,
       cm.DateJoined, l.Name AS CurrentLocation, ms.Status AS CurrentStatus,
       ns.NBAGamesPlayed, ns.NBAGamesWon
FROM NBAStats AS ns
JOIN ClubMember AS cm ON cm.MemberNo = ns.MemberNo
JOIN Person AS p ON p.PersonID = cm.PersonID
JOIN v_MemberStatus AS ms ON ms.MemberNo = cm.MemberNo
LEFT JOIN MemberLocation AS ml
  ON ml.MemberNo = cm.MemberNo AND ml.StartDate <= CURDATE()
 AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
LEFT JOIN Location AS l ON l.LocationID = ml.LocationID
LEFT JOIN MemberMeasurement AS mm
  ON mm.MemberNo = cm.MemberNo
 AND mm.MeasureDate = (
     SELECT MAX(m.MeasureDate)
     FROM MemberMeasurement AS m
     WHERE m.MemberNo = cm.MemberNo AND m.MeasureDate <= CURDATE()
 )
ORDER BY ns.NBAGamesWon DESC, mm.Height DESC, CurrentLocation DESC, p.FirstName, p.LastName;
