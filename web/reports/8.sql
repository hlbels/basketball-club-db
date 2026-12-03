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
