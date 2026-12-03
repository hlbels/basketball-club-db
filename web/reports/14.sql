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
