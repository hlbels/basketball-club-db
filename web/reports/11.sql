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
