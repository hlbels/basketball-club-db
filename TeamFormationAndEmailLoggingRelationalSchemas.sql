-- New relations for the main project 

-- The 'Has' relationship from the ER diagram is represented by the LocationID foreign key
-- To represent a team associated to a location
CREATE TABLE IF NOT EXISTS Team (
    TeamID INT AUTO_INCREMENT PRIMARY KEY,
    TeamName VARCHAR(80) NOT NULL,
    LocationID INT NOT NULL,

    FOREIGN KEY (LocationID)
        REFERENCES Location(LocationID)
);

CREATE TABLE IF NOT EXISTS Session (
    SessionID INT AUTO_INCREMENT PRIMARY KEY,
    SessionDate DATE NOT NULL,
    SessionStartTime TIME NOT NULL,
    SessionType ENUM('Game', 'Training') NOT NULL,
    Address VARCHAR(255) NOT NULL
);

-- A team formation represents a team (might have existed for a long time or a newly created team) and that specific assignment of players done for a session
-- for this reason, it references a team, a session, and a personnel who needs to be a coach.
CREATE TABLE IF NOT EXISTS TeamFormation (
    FormationID INT AUTO_INCREMENT PRIMARY KEY,
    TeamID INT NOT NULL,
    SessionID INT NOT NULL,
    HeadCoachID INT NOT NULL,
    Score INT,

    FOREIGN KEY (TeamID)
        REFERENCES Team(TeamID),

    FOREIGN KEY (SessionID)
        REFERENCES Session(SessionID),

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
        REFERENCES TeamFormation(FormationID),

    FOREIGN KEY (MemberNo)
        REFERENCES ClubMember(MemberNo)
);

-- required for logging email
-- we are intentionally not creating foreign key constraints
-- location names might, for the locations that might have already sent emails.
-- Similarly, Receiver's (Members) email migth changes
CREATE TABLE IF NOT EXISTS Email (
    EmailID INT AUTO_INCREMENT PRIMARY KEY,
    EmailDateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Sender VARCHAR(80) NOT NULL,
    Receiver VARCHAR(100) NOT NULL,
    Subject VARCHAR(255) NOT NULL,
    BodyPreview VARCHAR(100) NOT NULL
);


