/*
15. Get a detailed report on the CBCS club. The report includes location name, location
type (Head/branch), city, province, maximum capacity, current general manager’s first
name and last-name, current number of salaried personnels, current number of
volunteer personnels, number of active minor club members, number of active major
club members, number of inactive minor club members, number of inactive major club
members, and number of members who participated in NBA games, number of
members who participated in NBA games and won the game. Results should be
displayed sorted in ascending order by location name.
*/

USE upc353_2;

WITH

-- Retrieve current managers of each location.
LocationManagers AS (
    SELECT personnel_assignment.LocationID,
           person.FirstName,
           person.LastName
    FROM PersonnelAssignment personnel_assignment
    JOIN Person person
        ON personnel_assignment.PersonID = person.PersonID
    WHERE personnel_assignment.StartDate <= CURDATE()
      AND (personnel_assignment.EndDate IS NULL OR personnel_assignment.EndDate >= CURDATE())
      AND personnel_assignment.Position IN (
          'General Manager', 'Manager'
      )
),

-- Count salaried and volunteer personnel.
PersonnelStatistics AS (
    SELECT personnel_assignment.LocationID,
           SUM(personnel.Mandate = 'Salaried') AS SalariedCount,
           SUM(personnel.Mandate = 'Volunteer') AS VolunteerCount
    FROM PersonnelAssignment personnel_assignment
    JOIN Personnel personnel
        ON personnel_assignment.PersonID = personnel.PersonID
    WHERE personnel_assignment.StartDate <= CURDATE()
      AND (personnel_assignment.EndDate IS NULL OR personnel_assignment.EndDate >= CURDATE())
    GROUP BY personnel_assignment.LocationID
),

-- Retrieve members, their current locations, ages and status.
CurrentMembers AS (
    SELECT club_member.MemberNo,
           member_location.LocationID,
           TIMESTAMPDIFF(YEAR, person.DOB, CURDATE()) AS Age,
           member_status.Status
    FROM ClubMember club_member
    JOIN Person person
        ON club_member.PersonID = person.PersonID
    JOIN MemberLocation member_location
        ON club_member.MemberNo = member_location.MemberNo
    JOIN v_MemberStatus member_status
        ON club_member.MemberNo = member_status.MemberNo
    WHERE member_location.StartDate <= CURDATE()
      AND (member_location.EndDate IS NULL OR member_location.EndDate >= CURDATE())
),

-- Count members in the four membership categories.
MembershipStatistics AS (
    SELECT LocationID,
           SUM(Age < 17 AND CAST(Status AS BINARY) = 'Active') AS ActiveMinors,
           SUM(Age >= 17 AND CAST(Status AS BINARY) = 'Active') AS ActiveMajors,
           SUM(Age < 17 AND CAST(Status AS BINARY) = 'Inactive') AS InactiveMinors,
           SUM(Age >= 17 AND CAST(Status AS BINARY) = 'Inactive') AS InactiveMajors
    FROM CurrentMembers
    GROUP BY LocationID
),

-- Retrieve members who have won at least one NBA game.
NBAWinners AS (
    SELECT DISTINCT nba_play.MemberNo
    FROM NBAPlay nba_play
    JOIN NBAGame nba_game
        ON nba_play.GameID = nba_game.GameID
    WHERE (nba_play.TeamPlayedFor = nba_game.TeamOne
           AND nba_game.TeamOneScore > nba_game.TeamTwoScore)
       OR (nba_play.TeamPlayedFor = nba_game.TeamTwo
           AND nba_game.TeamTwoScore > nba_game.TeamOneScore)
),

-- Count distinct NBA participants and winners per location.
NBAStatistics AS (
    SELECT current_member.LocationID,
           COUNT(DISTINCT nba_play.MemberNo) AS NBAParticipants,
           COUNT(DISTINCT nba_winner.MemberNo) AS NBAWinningMembers
    FROM CurrentMembers current_member
    LEFT JOIN NBAPlay nba_play
        ON current_member.MemberNo = nba_play.MemberNo
    LEFT JOIN NBAWinners nba_winner
        ON current_member.MemberNo = nba_winner.MemberNo
    GROUP BY current_member.LocationID
)

-- Combine all the information to produce the final report.
SELECT location.Name AS LocationName,
       location.Type AS LocationType,
       postal_area.City,
       postal_area.Province,
       location.MaxCapacity,

       manager.FirstName AS ManagerFirstName,
       manager.LastName AS ManagerLastName,

       COALESCE(ps.SalariedCount, 0) AS SalariedCount,
       COALESCE(ps.VolunteerCount, 0) AS VolunteerCount,

       COALESCE(ms.ActiveMinors, 0) AS ActiveMinors,
       COALESCE(ms.ActiveMajors, 0) AS ActiveMajors,
       COALESCE(ms.InactiveMinors, 0) AS InactiveMinors,
       COALESCE(ms.InactiveMajors, 0) AS InactiveMajors,

       COALESCE(ns.NBAParticipants, 0) AS NBAParticipants,
       COALESCE(ns.NBAWinningMembers, 0) AS NBAWinningMembers

FROM Location location
JOIN PostalArea postal_area
    ON location.PostalCode = postal_area.PostalCode
LEFT JOIN LocationManagers manager
    ON location.LocationID = manager.LocationID
LEFT JOIN PersonnelStatistics ps
    ON location.LocationID = ps.LocationID
LEFT JOIN MembershipStatistics ms
    ON location.LocationID = ms.LocationID
LEFT JOIN NBAStatistics ns
    ON location.LocationID = ns.LocationID

ORDER BY location.Name;
