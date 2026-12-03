-- Retrieve all game assignments for the given
    -- location and period of time.
    WITH GameAssignments AS (
        SELECT player_assignment.MemberNo,
               session.SessionID,
               session.SessionDate,
               session.SessionStartTime,
               session.Address
        FROM Location location
        JOIN Team team
            ON location.LocationID = team.LocationID
        JOIN TeamFormation team_formation
            ON team.TeamID = team_formation.TeamID
        JOIN PlayerAssignment player_assignment
            ON team_formation.FormationID =
               player_assignment.FormationID
        JOIN Session session
            ON team_formation.SessionID = session.SessionID
        WHERE location.Name = ?
          AND session.SessionDate >= ?
          AND session.SessionDate <= ?
          AND session.SessionType = 'Game'
    ),

    -- Identify members assigned to at least two
    -- different games on the same day.
    QualifiedMembers AS (
        SELECT MemberNo,
               SessionDate
        FROM GameAssignments
        GROUP BY MemberNo, SessionDate
        HAVING COUNT(DISTINCT SessionID) >= 2
    )

    -- Retrieve the details of each qualifying game.
    SELECT person.FirstName,
           person.LastName,
           game.SessionDate,
           game.SessionStartTime,
           game.Address
    FROM GameAssignments game
    JOIN QualifiedMembers qualified
        ON game.MemberNo = qualified.MemberNo
        AND game.SessionDate = qualified.SessionDate
    JOIN ClubMember club_member
        ON game.MemberNo = club_member.MemberNo
    JOIN Person person
        ON club_member.PersonID = person.PersonID
    ORDER BY person.FirstName,
             person.LastName,
             game.SessionDate,
             game.SessionStartTime;
