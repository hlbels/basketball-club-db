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
