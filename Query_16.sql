/*
16. For a given period of time and for a given location, get a list of club members who were
assigned to at least two games on the same day. The list should include the club
member’s first-name, last-name, start date, time and address of each game played on
the same day. For example, the period of time could be from July 21st, 2026, to July
31st, 2026

if we join, session, with team formation, and player assignment
we will have complete information about a session

now, in the combined table, if we groupby on session date then essentially we get the same info
what the previous table described but in a single day and crucially we will know in a single day
how many sessions are taking place.

Then if we groupby on member no, then we can know for a member, in a day how many sessions he is taking part in
*/

USE upc353_2;

DROP PROCEDURE IF EXISTS GetMembersWithMultipleGames;

DELIMITER $$

CREATE PROCEDURE GetMembersWithMultipleGames(
    IN p_location_name VARCHAR(256),
    IN p_start_date DATE,
    IN p_end_date DATE
)
BEGIN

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
        WHERE location.Name = p_location_name
          AND session.SessionDate >= p_start_date
          AND session.SessionDate <= p_end_date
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

END$$

DELIMITER ;

CALL GetMembersWithMultipleGames(
    'Montreal Head',
    '2026-07-21',
    '2026-07-31'
);