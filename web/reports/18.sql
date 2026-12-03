WITH GameTotals AS (
    SELECT pa.MemberNo, t.LocationID, COUNT(DISTINCT s.SessionID) AS GamesAssigned
    FROM PlayerAssignment pa JOIN TeamFormation tf ON tf.FormationID = pa.FormationID
    JOIN Team t ON t.TeamID = tf.TeamID JOIN `Session` s ON s.SessionID = tf.SessionID
    WHERE s.SessionType = 'Game' AND NOT EXISTS (
        SELECT 1 FROM PlayerAssignment training
        JOIN TeamFormation f ON f.FormationID = training.FormationID
        JOIN `Session` session_row ON session_row.SessionID = f.SessionID
        WHERE training.MemberNo = pa.MemberNo AND session_row.SessionType = 'Training'
    )
    GROUP BY pa.MemberNo, t.LocationID
), LatestMeasurement AS (
    SELECT m.*, ROW_NUMBER() OVER (PARTITION BY MemberNo ORDER BY MeasureDate DESC) AS Recency
    FROM MemberMeasurement m WHERE MeasureDate <= CURDATE()
)
SELECT l.Name AS LocationName, p.FirstName, p.LastName, cm.MemberNo,
       TIMESTAMPDIFF(YEAR,p.DOB,CURDATE()) AS Age, mm.Height, g.GamesAssigned
FROM GameTotals g JOIN Location l ON l.LocationID = g.LocationID
JOIN ClubMember cm ON cm.MemberNo = g.MemberNo JOIN Person p ON p.PersonID = cm.PersonID
LEFT JOIN LatestMeasurement mm ON mm.MemberNo = cm.MemberNo AND mm.Recency = 1
ORDER BY l.Name, g.GamesAssigned, cm.MemberNo;
