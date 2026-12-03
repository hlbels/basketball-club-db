use upc353_2;

-- A team represents an entity closely related to a location.
-- If a location is linked to a session that is linked to a session that is either in progress or completed it can't be deleted or updated.
-- If its possible to update team, its location can't be updated if any team formation is linked to it, first remove its team formation.
CREATE TABLE IF NOT EXISTS Team (
    TeamID INT AUTO_INCREMENT PRIMARY KEY,
    TeamName VARCHAR(80) NOT NULL,
    LocationID INT NOT NULL,

    FOREIGN KEY (LocationID)
        REFERENCES Location(LocationID)
);

-- Represents the session entity
-- Session can only be updated only when it is in Scheduled
-- Can only be deleted, in scheduled, if deleted, all team formation and player assignment will also be deleted
-- Status can only go forward and can't go backward
-- Once in progress, the Session can't be altered it has become immutable, because we are preserving historical data.
CREATE TABLE IF NOT EXISTS Session (
    SessionID INT AUTO_INCREMENT PRIMARY KEY,
    SessionDate DATE NOT NULL,
    SessionStartTime TIME NOT NULL,
    SessionType ENUM('Game', 'Training') NOT NULL,
    Address VARCHAR(255) NOT NULL,

    Status ENUM(
        'Scheduled',
        'InProgress',
        'Completed'
    ) NOT NULL DEFAULT 'Scheduled'
);


-- A team formation is a session specific, collection of players under a team.
-- its meant to be a snapshot, in time, and can't exist independently without a session in place,  a team formation can only be updated if the session it is references is in scheduled, once in progress, it can't be updated or deleted.
-- Its team can be updated only if no players are assigned yet, if players are assigned, remove the player assignments first
-- Headcoach can be updated anytime, as long as the TeamFormation entity itself is mutable
CREATE TABLE IF NOT EXISTS TeamFormation (
    FormationID INT AUTO_INCREMENT PRIMARY KEY,
    TeamID INT NOT NULL,
    SessionID INT NOT NULL,
    HeadCoachID INT NOT NULL,
    Score INT,

    FOREIGN KEY (TeamID)
        REFERENCES Team(TeamID)
        ON DELETE CASCADE,

    FOREIGN KEY (SessionID)
        REFERENCES Session(SessionID)
        ON DELETE CASCADE,

    FOREIGN KEY (HeadCoachID)
        REFERENCES Personnel(PersonID),

    -- A team can't more than one formation for a specific session
    UNIQUE (TeamID, SessionID),

	-- do you really wan't negative scores.
    CHECK (Score >= 0)
);


-- this table is used to store information for assignment of players to team formations
CREATE TABLE IF NOT EXISTS PlayerAssignment (
    FormationID INT NOT NULL,
    MemberNo INT NOT NULL,

    Position ENUM(
        'Point Guard',
        'Shooting Guard',
        'Small Forward',
        'Power Forward',
        'Center'
    ) NOT NULL,

	-- need to make sure a member is not assigned more than once to a formation
    PRIMARY KEY (FormationID, MemberNo),

    FOREIGN KEY (FormationID)
        REFERENCES TeamFormation(FormationID)
        On DELETE CASCADE,

    FOREIGN KEY (MemberNo)
        REFERENCES ClubMember(MemberNo)
);