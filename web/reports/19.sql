WITH AllRoles AS (
    SELECT pa.MemberNo, COUNT(DISTINCT tf.SessionID) AS SessionsAssigned
    FROM PlayerAssignment pa JOIN TeamFormation tf ON tf.FormationID = pa.FormationID
    JOIN `Session` s ON s.SessionID = tf.SessionID
    WHERE s.SessionDate BETWEEN ? AND ?
    GROUP BY pa.MemberNo
    HAVING COUNT(DISTINCT pa.Position) = 5
), LatestMeasurement AS (
    SELECT m.*, ROW_NUMBER() OVER (PARTITION BY MemberNo ORDER BY MeasureDate DESC) AS Recency
    FROM MemberMeasurement m WHERE MeasureDate <= CURDATE()
), LatestLocation AS (
    SELECT ml.*, ROW_NUMBER() OVER (
        PARTITION BY MemberNo ORDER BY (EndDate IS NULL OR EndDate >= CURDATE()) DESC,
        StartDate DESC, MemberLocationID DESC
    ) AS Recency
    FROM MemberLocation ml WHERE StartDate <= CURDATE()
)
SELECT l.Name AS LocationName, p.FirstName, p.LastName, cm.MemberNo,
       TIMESTAMPDIFF(YEAR,p.DOB,CURDATE()) AS Age, mm.Height, a.SessionsAssigned
FROM AllRoles a JOIN ClubMember cm ON cm.MemberNo = a.MemberNo
JOIN Person p ON p.PersonID = cm.PersonID
LEFT JOIN LatestLocation ml ON ml.MemberNo = cm.MemberNo AND ml.Recency = 1
LEFT JOIN Location l ON l.LocationID = ml.LocationID
LEFT JOIN LatestMeasurement mm ON mm.MemberNo = cm.MemberNo AND mm.Recency = 1
ORDER BY l.Name, cm.MemberNo;
