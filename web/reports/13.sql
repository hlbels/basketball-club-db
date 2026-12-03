WITH ClubSessions AS (
    SELECT ml.MemberLocationID,
           COUNT(DISTINCT CASE WHEN s.SessionType = 'Game' THEN s.SessionID END) AS ClubGames,
           COUNT(DISTINCT CASE WHEN s.SessionType = 'Training' THEN s.SessionID END) AS TrainingSessions
    FROM MemberLocation AS ml
    JOIN PlayerAssignment AS pa ON pa.MemberNo = ml.MemberNo
    JOIN TeamFormation AS tf ON tf.FormationID = pa.FormationID
    JOIN Team AS t ON t.TeamID = tf.TeamID AND t.LocationID = ml.LocationID
    JOIN `Session` AS s ON s.SessionID = tf.SessionID
    WHERE ml.MemberNo = ?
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
    WHERE np.MemberNo = ?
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
WHERE cm.MemberNo = ?
ORDER BY ml.StartDate, ml.MemberLocationID;
