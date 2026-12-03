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
  )
ORDER BY LocationName, p.FirstName, p.LastName;
