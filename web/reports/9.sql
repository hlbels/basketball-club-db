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
