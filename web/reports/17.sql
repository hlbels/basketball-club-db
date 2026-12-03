WITH NBAStats AS (
    SELECT np.MemberNo, COUNT(*) AS GamesPlayed,
           SUM(CASE WHEN (np.TeamPlayedFor = ng.TeamOne AND ng.TeamOneScore > ng.TeamTwoScore)
                      OR (np.TeamPlayedFor = ng.TeamTwo AND ng.TeamTwoScore > ng.TeamOneScore)
                    THEN 1 ELSE 0 END) AS GamesWon
    FROM NBAPlay np JOIN NBAGame ng ON ng.GameID = np.GameID
    GROUP BY np.MemberNo
), LatestFamilyLink AS (
    SELECT mf.*, ROW_NUMBER() OVER (
        PARTITION BY mf.FamilyPersonID, mf.MemberNo
        ORDER BY mf.StartDate DESC, mf.MemberFamilyID DESC
    ) AS LinkRank
    FROM MemberFamily mf
    WHERE mf.StartDate <= CURDATE() AND mf.GuardianRole = 'Primary'
), LatestMeasurement AS (
    SELECT m.*, ROW_NUMBER() OVER (PARTITION BY MemberNo ORDER BY MeasureDate DESC) AS Recency
    FROM MemberMeasurement m WHERE MeasureDate <= CURDATE()
)
SELECT guardian.FirstName AS GuardianFirstName, guardian.LastName AS GuardianLastName,
       cm.MemberNo, player.FirstName, player.LastName, player.DOB, mm.Height,
       ns.GamesPlayed, ns.GamesWon, mf.RelationshipType
FROM LatestFamilyLink mf
JOIN Person guardian ON guardian.PersonID = mf.FamilyPersonID
JOIN NBAStats ns ON ns.MemberNo = mf.MemberNo
JOIN ClubMember cm ON cm.MemberNo = mf.MemberNo
JOIN Person player ON player.PersonID = cm.PersonID
LEFT JOIN LatestMeasurement mm ON mm.MemberNo = cm.MemberNo AND mm.Recency = 1
WHERE mf.LinkRank = 1 AND EXISTS (
    SELECT 1 FROM LatestFamilyLink q JOIN NBAStats wins ON wins.MemberNo = q.MemberNo
    WHERE q.FamilyPersonID = mf.FamilyPersonID AND wins.GamesWon > 0
)
ORDER BY ns.GamesWon DESC, guardian.LastName, guardian.FirstName, cm.MemberNo;
