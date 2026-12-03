-- =====================================================================
-- COMP 353 - CBCS | Dummy Data Population
-- Target database: upc353_2 (MySQL 8.0+)
-- =====================================================================
-- Run ONCE on a fresh database after both schema scripts, MembershipDataAndView
-- and all final triggers have been installed. The Updated* triggers replace
-- corresponding older triggers; do not reinstall the old versions afterward.
-- The old combined trigger file also defines MemberLocation protections.
-- Fixed IDs make the sample easy to inspect and reference in query tests.
-- No existing records are deleted; this is not a rerunnable seed script.
-- All names, identifiers, addresses, game outcomes and emails are fictional.
--
-- Run the entire file on ONE connection with stop-on-error enabled.
-- If any statement fails, stop and execute ROLLBACK; then
-- SET SESSION timestamp = DEFAULT; in that same connection.
-- The session clock is temporarily simulated ONLY to seed past sessions
-- through the normal triggers; it is restored before future scheduling.
-- No triggers or foreign key checks are disabled.
-- Intended demo date: December 2026 (membership status depends on CURDATE()).
-- =====================================================================

USE upc353_2;
START TRANSACTION;


-- =====================================================================
-- 01. POSTAL AREAS
-- =====================================================================
INSERT INTO PostalArea (PostalCode, City, Province)
VALUES
    ('H2X 1Y4', 'Montreal', 'QC'),
    ('H7N 1A1', 'Laval', 'QC'),
    ('J4K 2T4', 'Longueuil', 'QC'),
    ('J4W 1L2', 'Brossard', 'QC'),
    ('G1R 2L3', 'Quebec City', 'QC');


-- =====================================================================
-- 02. LOCATIONS AND PHONE NUMBERS
-- =====================================================================
-- Five locations allow five result rows for the location report (Q15).
INSERT INTO Location (LocationID, Name, Type, Street, PostalCode, WebAddress, MaxCapacity)
VALUES
    (1, 'Montreal Head', 'Head', '100 Demo Arena Road', 'H2X 1Y4', 'https://cbcs-1.example.com', 120),
    (2, 'Laval Branch', 'Branch', '200 Demo Arena Road', 'H7N 1A1', 'https://cbcs-2.example.com', 80),
    (3, 'Longueuil Branch', 'Branch', '300 Demo Arena Road', 'J4K 2T4', 'https://cbcs-3.example.com', 70),
    (4, 'Brossard Branch', 'Branch', '400 Demo Arena Road', 'J4W 1L2', 'https://cbcs-4.example.com', 50),
    (5, 'Quebec City Branch', 'Branch', '500 Demo Arena Road', 'G1R 2L3', 'https://cbcs-5.example.com', 90);

INSERT INTO LocationPhone (LocationID, PhoneNumber)
VALUES
    (1, '514-555-0191'),
    (2, '514-555-0192'),
    (3, '514-555-0193'),
    (4, '514-555-0194'),
    (5, '514-555-0195'),
    (1, '514-555-0196');


-- =====================================================================
-- 03. PERSON RECORDS
-- =====================================================================
-- IDs 1-12: personnel; 101-115: family members; 201-219: club members.
-- Personnel identities
INSERT INTO Person (PersonID, FirstName, LastName, DOB, SSN, MedCardNo, PhoneNumber, EmailAddress, Street, PostalCode)
VALUES
    (1, 'Daniel', 'Roy', '1975-04-12', '000-000-001', 'TEST-0001', '514-555-0101', 'daniel.roy1@example.com', '101 Sample Street', 'H2X 1Y4'),
    (2, 'Sophie', 'Gagnon', '1980-08-20', '000-000-002', 'TEST-0002', '514-555-0102', 'sophie.gagnon2@example.com', '102 Sample Street', 'H2X 1Y4'),
    (3, 'Marc', 'Bouchard', '1982-02-14', '000-000-003', 'TEST-0003', '514-555-0103', 'marc.bouchard3@example.com', '103 Sample Street', 'H2X 1Y4'),
    (4, 'Julie', 'Lavoie', '1985-11-03', '000-000-004', 'TEST-0004', '514-555-0104', 'julie.lavoie4@example.com', '104 Sample Street', 'H2X 1Y4'),
    (5, 'Eric', 'Morin', '1988-06-17', '000-000-005', 'TEST-0005', '514-555-0105', 'eric.morin5@example.com', '105 Sample Street', 'H2X 1Y4'),
    (6, 'Patrick', 'Fortin', '1983-10-15', '000-000-006', 'TEST-0006', '514-555-0106', 'patrick.fortin6@example.com', '106 Sample Street', 'H7N 1A1'),
    (7, 'Nadia', 'Bergeron', '1986-03-22', '000-000-007', 'TEST-0007', '514-555-0107', 'nadia.bergeron7@example.com', '107 Sample Street', 'J4K 2T4'),
    (8, 'Simon', 'Pelletier', '1981-09-09', '000-000-008', 'TEST-0008', '514-555-0108', 'simon.pelletier8@example.com', '108 Sample Street', 'J4W 1L2'),
    (9, 'Isabelle', 'Cote', '1979-12-05', '000-000-009', 'TEST-0009', '514-555-0109', 'isabelle.cote9@example.com', '109 Sample Street', 'G1R 2L3'),
    (10, 'Alex', 'Girard', '1990-05-18', '000-000-010', 'TEST-0010', '514-555-0110', 'alex.girard10@example.com', '110 Sample Street', 'H2X 1Y4'),
    (11, 'Camille', 'Renaud', '1991-07-30', '000-000-011', 'TEST-0011', '514-555-0111', 'camille.renaud11@example.com', '111 Sample Street', 'H7N 1A1'),
    (12, 'Mathieu', 'Dube', '1989-01-26', '000-000-012', 'TEST-0012', '514-555-0112', 'mathieu.dube12@example.com', '112 Sample Street', 'J4K 2T4');

-- Family member identities
INSERT INTO Person (PersonID, FirstName, LastName, DOB, SSN, MedCardNo, PhoneNumber, EmailAddress, Street, PostalCode)
VALUES
    (101, 'Paul', 'Martin', '1979-02-06', '000-000-013', 'TEST-0013', '514-555-0113', 'paul.martin101@example.com', '201 Sample Street', 'J4K 2T4'),
    (102, 'Marie', 'Bernard', '1980-04-14', '000-000-014', 'TEST-0014', '514-555-0114', 'marie.bernard102@example.com', '202 Sample Street', 'H2X 1Y4'),
    (103, 'Jean', 'Tremblay', '1978-09-15', '000-000-015', 'TEST-0015', '514-555-0115', 'jean.tremblay103@example.com', '203 Sample Street', 'H2X 1Y4'),
    (104, 'Anne', 'Gauthier', '1981-08-22', '000-000-016', 'TEST-0016', '514-555-0116', 'anne.gauthier104@example.com', '204 Sample Street', 'H2X 1Y4'),
    (105, 'David', 'Leblanc', '1977-03-01', '000-000-017', 'TEST-0017', '514-555-0117', 'david.leblanc105@example.com', '205 Sample Street', 'H2X 1Y4'),
    (106, 'Louise', 'Simard', '1983-04-09', '000-000-018', 'TEST-0018', '514-555-0118', 'louise.simard106@example.com', '206 Sample Street', 'H7N 1A1'),
    (107, 'Robert', 'Poirier', '1984-05-11', '000-000-019', 'TEST-0019', '514-555-0119', 'robert.poirier107@example.com', '207 Sample Street', 'J4K 2T4'),
    (108, 'Elise', 'Benoit', '1986-03-12', '000-000-020', 'TEST-0020', '514-555-0120', 'elise.benoit108@example.com', '208 Sample Street', 'J4W 1L2'),
    (109, 'Karine', 'Moreau', '1982-06-08', '000-000-021', 'TEST-0021', '514-555-0121', 'karine.moreau109@example.com', '209 Sample Street', 'G1R 2L3'),
    (110, 'Michel', 'Landry', '1980-10-18', '000-000-022', 'TEST-0022', '514-555-0122', 'michel.landry110@example.com', '210 Sample Street', 'H2X 1Y4'),
    (111, 'Thomas', 'Richard', '1984-01-21', '000-000-023', 'TEST-0023', '514-555-0123', 'thomas.richard111@example.com', '211 Sample Street', 'H2X 1Y4'),
    (112, 'Aline', 'Fournier', '1985-04-20', '000-000-024', 'TEST-0024', '514-555-0124', 'aline.fournier112@example.com', '212 Sample Street', 'H7N 1A1'),
    (113, 'Olivier', 'Leduc', '1986-07-14', '000-000-025', 'TEST-0025', '514-555-0125', 'olivier.leduc113@example.com', '213 Sample Street', 'J4K 2T4'),
    (114, 'Nathalie', 'Gilles', '1987-09-23', '000-000-026', 'TEST-0026', '514-555-0126', 'nathalie.gilles114@example.com', '214 Sample Street', 'J4W 1L2'),
    (115, 'Vincent', 'Caron', '1983-12-12', '000-000-027', 'TEST-0027', '514-555-0127', 'vincent.caron115@example.com', '215 Sample Street', 'G1R 2L3');

-- Club member identities (PersonID = MemberNo - 800)
INSERT INTO Person (PersonID, FirstName, LastName, DOB, SSN, MedCardNo, PhoneNumber, EmailAddress, Street, PostalCode)
VALUES
    (201, 'Emma', 'Martin', '2007-10-15', '000-000-028', 'TEST-0028', '514-555-0128', 'emma.martin201@example.com', '301 Sample Street', 'H2X 1Y4'),
    (202, 'Olivia', 'Bernard', '2007-11-12', '000-000-029', 'TEST-0029', '514-555-0129', 'olivia.bernard202@example.com', '302 Sample Street', 'H2X 1Y4'),
    (203, 'Charlotte', 'Tremblay', '2007-09-20', '000-000-030', 'TEST-0030', '514-555-0130', 'charlotte.tremblay203@example.com', '303 Sample Street', 'H2X 1Y4'),
    (204, 'Alice', 'Gauthier', '2007-12-10', '000-000-031', 'TEST-0031', '514-555-0131', 'alice.gauthier204@example.com', '304 Sample Street', 'H2X 1Y4'),
    (205, 'Mia', 'Leblanc', '2007-08-14', '000-000-032', 'TEST-0032', '514-555-0132', 'mia.leblanc205@example.com', '305 Sample Street', 'H2X 1Y4'),
    (206, 'Lea', 'Simard', '2010-06-02', '000-000-033', 'TEST-0033', '514-555-0133', 'lea.simard206@example.com', '306 Sample Street', 'H7N 1A1'),
    (207, 'Chloe', 'Mercier', '2002-05-16', '000-000-034', 'TEST-0034', '514-555-0134', 'chloe.mercier207@example.com', '307 Sample Street', 'H7N 1A1'),
    (208, 'Sarah', 'Rousseau', '2003-08-11', '000-000-035', 'TEST-0035', '514-555-0135', 'sarah.rousseau208@example.com', '308 Sample Street', 'H7N 1A1'),
    (209, 'Zoe', 'Paquette', '2004-03-19', '000-000-036', 'TEST-0036', '514-555-0136', 'zoe.paquette209@example.com', '309 Sample Street', 'H7N 1A1'),
    (210, 'Eva', 'Lemieux', '2005-09-25', '000-000-037', 'TEST-0037', '514-555-0137', 'eva.lemieux210@example.com', '310 Sample Street', 'H7N 1A1'),
    (211, 'Jade', 'Carriere', '2002-07-10', '000-000-038', 'TEST-0038', '514-555-0138', 'jade.carriere211@example.com', '311 Sample Street', 'J4K 2T4'),
    (212, 'Rose', 'Poirier', '2011-02-08', '000-000-039', 'TEST-0039', '514-555-0139', 'rose.poirier212@example.com', '312 Sample Street', 'J4K 2T4'),
    (213, 'Clara', 'Hebert', '2003-12-04', '000-000-040', 'TEST-0040', '514-555-0140', 'clara.hebert213@example.com', '313 Sample Street', 'J4K 2T4'),
    (214, 'Anna', 'Beaulieu', '2004-04-22', '000-000-041', 'TEST-0041', '514-555-0141', 'anna.beaulieu214@example.com', '314 Sample Street', 'J4K 2T4'),
    (215, 'Nina', 'Desjardins', '2005-06-13', '000-000-042', 'TEST-0042', '514-555-0142', 'nina.desjardins215@example.com', '315 Sample Street', 'J4K 2T4'),
    (216, 'Lily', 'Benoit', '2012-04-16', '000-000-043', 'TEST-0043', '514-555-0143', 'lily.benoit216@example.com', '316 Sample Street', 'J4W 1L2'),
    (217, 'Sofia', 'Moreau', '2010-09-18', '000-000-044', 'TEST-0044', '514-555-0144', 'sofia.moreau217@example.com', '317 Sample Street', 'G1R 2L3'),
    (218, 'Noah', 'Landry', '2011-11-09', '000-000-045', 'TEST-0045', '514-555-0145', 'noah.landry218@example.com', '318 Sample Street', 'H2X 1Y4'),
    (219, 'Lucas', 'Perron', '1999-02-20', '000-000-046', 'TEST-0046', '514-555-0146', 'lucas.perron219@example.com', '319 Sample Street', 'H7N 1A1');


-- =====================================================================
-- 04. PERSONNEL AND PERSONNEL ASSIGNMENTS
-- =====================================================================
-- Head positions are restricted to Montreal. Branch managers use Position = Manager.
-- Three coaches cover the three teams. Alex has a previous Laval assignment.
INSERT INTO Personnel (PersonID, Role, Mandate)
VALUES
    (1, 'Administrator', 'Salaried'),
    (2, 'Administrator', 'Salaried'),
    (3, 'Administrator', 'Volunteer'),
    (4, 'Administrator', 'Salaried'),
    (5, 'Administrator', 'Volunteer'),
    (6, 'Administrator', 'Salaried'),
    (7, 'Administrator', 'Salaried'),
    (8, 'Administrator', 'Volunteer'),
    (9, 'Administrator', 'Salaried'),
    (10, 'Coach', 'Salaried'),
    (11, 'Coach', 'Volunteer'),
    (12, 'Coach', 'Salaried');

INSERT INTO PersonnelAssignment (PersonID, LocationID, Position, StartDate, EndDate)
VALUES
    (10, 2, 'Other', '2023-01-01', '2023-12-31'),
    (1, 1, 'General Manager', '2024-01-01', NULL),
    (2, 1, 'Deputy Manager', '2024-01-01', NULL),
    (3, 1, 'Treasurer', '2024-01-01', NULL),
    (4, 1, 'Secretary', '2024-01-01', NULL),
    (5, 1, 'Administrator', '2024-01-01', NULL),
    (6, 2, 'Manager', '2024-01-01', NULL),
    (7, 3, 'Manager', '2024-01-01', NULL),
    (8, 4, 'Manager', '2024-01-01', NULL),
    (9, 5, 'Manager', '2024-01-01', NULL),
    (10, 1, 'Other', '2024-01-01', NULL),
    (11, 2, 'Other', '2024-01-01', NULL),
    (12, 3, 'Other', '2024-01-01', NULL);


-- =====================================================================
-- 05. FAMILY MEMBERS AND FAMILY LOCATION HISTORY
-- =====================================================================
-- 101-105: former guardians of adult NBA players (Q17).
-- 106-110: current guardians of minors. 111-115: never linked to any member (Q12).
INSERT INTO FamilyMember (PersonID)
VALUES
    (101),
    (102),
    (103),
    (104),
    (105),
    (106),
    (107),
    (108),
    (109),
    (110),
    (111),
    (112),
    (113),
    (114),
    (115);

INSERT INTO FamilyLocation (PersonID, LocationID, StartDate, EndDate)
VALUES
    (101, 2, '2024-01-01', '2024-03-31'),
    (101, 4, '2024-04-01', '2024-06-30'),
    (101, 5, '2024-07-01', '2024-09-30'),
    (101, 3, '2024-10-01', NULL),
    (102, 1, '2024-01-01', NULL),
    (103, 1, '2024-01-01', NULL),
    (104, 1, '2024-01-01', NULL),
    (105, 1, '2024-01-01', NULL),
    (106, 2, '2024-01-01', NULL),
    (107, 3, '2024-01-01', NULL),
    (108, 4, '2024-01-01', NULL),
    (109, 5, '2024-01-01', NULL),
    (110, 1, '2024-01-01', NULL),
    (111, 1, '2024-01-01', NULL),
    (112, 2, '2024-01-01', NULL),
    (113, 3, '2024-01-01', NULL),
    (114, 4, '2024-01-01', NULL),
    (115, 5, '2024-01-01', NULL);


-- =====================================================================
-- 06. CLUB MEMBERS
-- =====================================================================
-- 1001-1005: Montreal adult women and fictional NBA winners.
-- 1006-1010: Laval team; 1011-1015: Longueuil team.
-- 1016-1017: additional active minor girls; 1018: inactive minor; 1019: inactive major.
INSERT INTO ClubMember (MemberNo, PersonID, DateJoined, Gender)
VALUES
    (1001, 201, '2024-01-01', 'Female'),
    (1002, 202, '2024-01-01', 'Female'),
    (1003, 203, '2024-01-01', 'Female'),
    (1004, 204, '2024-01-01', 'Female'),
    (1005, 205, '2024-01-01', 'Female'),
    (1006, 206, '2025-01-01', 'Female'),
    (1007, 207, '2025-01-01', 'Female'),
    (1008, 208, '2025-01-01', 'Female'),
    (1009, 209, '2025-01-01', 'Female'),
    (1010, 210, '2025-01-01', 'Female'),
    (1011, 211, '2025-01-01', 'Female'),
    (1012, 212, '2025-01-01', 'Female'),
    (1013, 213, '2025-01-01', 'Female'),
    (1014, 214, '2025-01-01', 'Female'),
    (1015, 215, '2025-01-01', 'Female'),
    (1016, 216, '2025-01-01', 'Female'),
    (1017, 217, '2025-01-01', 'Female'),
    (1018, 218, '2025-01-01', 'Male'),
    (1019, 219, '2025-01-01', 'Male');


-- =====================================================================
-- 07. MEMBER LOCATION HISTORY
-- =====================================================================
-- Emma (1001) has five membership-location periods (Q13). She played for
-- Longueuil in 2025 and Montreal in 2026. Jade (1011) moved the other way.
-- All periods are inclusive and nonoverlapping.
INSERT INTO MemberLocation (MemberNo, LocationID, StartDate, EndDate)
VALUES
    (1001, 2, '2024-01-01', '2024-03-31'),
    (1001, 4, '2024-04-01', '2024-06-30'),
    (1001, 5, '2024-07-01', '2024-09-30'),
    (1001, 3, '2024-10-01', '2025-12-31'),
    (1001, 1, '2026-01-01', NULL),
    (1011, 1, '2025-01-01', '2025-12-31'),
    (1011, 3, '2026-01-01', NULL);

-- Members with no transfer history
INSERT INTO MemberLocation (MemberNo, LocationID, StartDate, EndDate)
VALUES
    (1002, 1, '2024-01-01', NULL),
    (1003, 1, '2024-01-01', NULL),
    (1004, 1, '2024-01-01', NULL),
    (1005, 1, '2024-01-01', NULL),
    (1006, 2, '2025-01-01', NULL),
    (1007, 2, '2025-01-01', NULL),
    (1008, 2, '2025-01-01', NULL),
    (1009, 2, '2025-01-01', NULL),
    (1010, 2, '2025-01-01', NULL),
    (1012, 3, '2025-01-01', NULL),
    (1013, 3, '2025-01-01', NULL),
    (1014, 3, '2025-01-01', NULL),
    (1015, 3, '2025-01-01', NULL),
    (1016, 4, '2025-01-01', NULL),
    (1017, 5, '2025-01-01', NULL),
    (1018, 1, '2025-01-01', NULL),
    (1019, 2, '2025-01-01', NULL);


-- =====================================================================
-- 08. MEMBER FAMILY ASSOCIATIONS
-- =====================================================================
-- The project defines a minor as 6-16. Former associations end just before age 17.
-- The supplied schema has no Primary/Secondary column: each sample has one guardian.
-- Q17 can use historical associations for adult NBA players.
INSERT INTO MemberFamily (MemberNo, FamilyPersonID, RelationshipType, StartDate, EndDate)
VALUES
    (1001, 101, 'Father', '2024-01-01', '2024-10-14'),
    (1002, 102, 'Mother', '2024-01-01', '2024-11-11'),
    (1003, 103, 'Father', '2024-01-01', '2024-09-19'),
    (1004, 104, 'Mother', '2024-01-01', '2024-12-09'),
    (1005, 105, 'Father', '2024-01-01', '2024-08-13'),
    (1006, 106, 'Mother', '2025-01-01', NULL),
    (1012, 107, 'Father', '2025-01-01', NULL),
    (1016, 108, 'Mother', '2025-01-01', NULL),
    (1017, 109, 'Mother', '2025-01-01', NULL),
    (1018, 110, 'Father', '2025-01-01', NULL);


-- =====================================================================
-- 09. HOBBIES AND MEMBER HOBBIES
-- =====================================================================
-- Q9: some members have hobbies other than basketball; some have no hobbies.
INSERT INTO Hobby (HobbyID, Name)
VALUES
    (1, 'Basketball'),
    (2, 'Soccer'),
    (3, 'Swimming'),
    (4, 'Tennis'),
    (5, 'Volleyball'),
    (6, 'Hockey');

INSERT INTO MemberHobby (MemberNo, HobbyID)
VALUES
    (1001, 1),
    (1001, 3),
    (1002, 1),
    (1003, 2),
    (1004, 4),
    (1005, 1),
    (1006, 1),
    (1007, 5),
    (1008, 1),
    (1009, 3),
    (1010, 2),
    (1011, 1),
    (1012, 1),
    (1013, 6),
    (1015, 4),
    (1016, 3),
    (1018, 2);


-- =====================================================================
-- 10. MEMBER MEASUREMENTS
-- =====================================================================
-- Annual measurement history. The five current minors tie at 185.0 cm (Q8).
-- 2024 measurements
INSERT INTO MemberMeasurement (MemberNo, MeasureDate, Height, Weight)
VALUES
    (1001, '2024-06-15', 175.0, 66.0),
    (1002, '2024-06-15', 172.0, 62.0),
    (1003, '2024-06-15', 177.0, 69.0),
    (1004, '2024-06-15', 168.0, 58.0),
    (1005, '2024-06-15', 173.0, 64.0);

-- 2025 measurements
INSERT INTO MemberMeasurement (MemberNo, MeasureDate, Height, Weight)
VALUES
    (1001, '2025-06-15', 178.0, 68.0),
    (1002, '2025-06-15', 175.0, 64.0),
    (1003, '2025-06-15', 180.0, 71.0),
    (1004, '2025-06-15', 171.0, 60.0),
    (1005, '2025-06-15', 176.0, 66.0),
    (1006, '2025-06-15', 182.0, 70.0),
    (1007, '2025-06-15', 176.0, 63.0),
    (1008, '2025-06-15', 180.0, 67.0),
    (1009, '2025-06-15', 172.0, 59.0),
    (1010, '2025-06-15', 177.0, 65.0),
    (1011, '2025-06-15', 180.0, 69.0),
    (1012, '2025-06-15', 182.0, 67.0),
    (1013, '2025-06-15', 175.0, 61.0),
    (1014, '2025-06-15', 179.0, 64.0),
    (1015, '2025-06-15', 182.0, 70.0),
    (1016, '2025-06-15', 182.0, 63.0),
    (1017, '2025-06-15', 182.0, 68.0),
    (1018, '2025-06-15', 182.0, 72.0),
    (1019, '2025-06-15', 190.0, 81.0);

-- 2026 measurements
INSERT INTO MemberMeasurement (MemberNo, MeasureDate, Height, Weight)
VALUES
    (1001, '2026-06-15', 181.0, 70.0),
    (1002, '2026-06-15', 178.0, 66.0),
    (1003, '2026-06-15', 183.0, 73.0),
    (1004, '2026-06-15', 174.0, 62.0),
    (1005, '2026-06-15', 179.0, 68.0),
    (1006, '2026-06-15', 185.0, 72.0),
    (1007, '2026-06-15', 176.0, 65.0),
    (1008, '2026-06-15', 180.0, 69.0),
    (1009, '2026-06-15', 172.0, 61.0),
    (1010, '2026-06-15', 177.0, 67.0),
    (1011, '2026-06-15', 180.0, 71.0),
    (1012, '2026-06-15', 185.0, 69.0),
    (1013, '2026-06-15', 175.0, 63.0),
    (1014, '2026-06-15', 179.0, 66.0),
    (1015, '2026-06-15', 182.0, 72.0),
    (1016, '2026-06-15', 185.0, 65.0),
    (1017, '2026-06-15', 185.0, 70.0),
    (1018, '2026-06-15', 185.0, 74.0),
    (1019, '2026-06-15', 190.0, 83.0);


-- =====================================================================
-- 11. MEMBERSHIP FEES AND PAYMENTS
-- =====================================================================
-- The supplied fee function uses age attained during the calendar year:
-- Minor (6-17): $100; Major (18+): $200. This differs from the project age
-- classification for members (minor 6-16), and is intentionally preserved.
-- For 2026 activity the 2025 fee must be fully paid. 1018 and 1019 underpay 2025.
-- Payments are dated after registration, with a maximum of four per year.
INSERT INTO MembershipFee (Category, MinAge, MaxAge, Fee)
VALUES ('Minor', 6, 17, 100.00), ('Major', 18, 9999, 200.00)
ON DUPLICATE KEY UPDATE Fee = VALUES(Fee), MinAge = VALUES(MinAge), MaxAge = VALUES(MaxAge);

-- 2024 membership fees
INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
VALUES
    (1001, '2024-01-05', 2024, 100, 'Credit'),
    (1002, '2024-01-05', 2024, 100, 'Cash'),
    (1003, '2024-01-05', 2024, 100, 'Debit'),
    (1004, '2024-01-05', 2024, 100, 'Credit'),
    (1005, '2024-01-05', 2024, 100, 'Cash');

-- 2025 membership fees
INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
VALUES
    (1001, '2025-01-05', 2025, 50, 'Debit'),
    (1001, '2025-02-05', 2025, 50, 'Debit'),
    (1001, '2025-03-05', 2025, 50, 'Debit'),
    (1001, '2025-04-05', 2025, 50, 'Debit'),
    (1002, '2025-01-05', 2025, 225, 'Credit'),
    (1003, '2025-01-05', 2025, 200, 'Debit'),
    (1004, '2025-01-05', 2025, 200, 'Credit'),
    (1005, '2025-01-05', 2025, 200, 'Cash'),
    (1006, '2025-01-05', 2025, 100, 'Debit'),
    (1007, '2025-01-05', 2025, 200, 'Credit'),
    (1008, '2025-01-05', 2025, 200, 'Cash'),
    (1009, '2025-01-05', 2025, 200, 'Debit'),
    (1010, '2025-01-05', 2025, 200, 'Credit'),
    (1011, '2025-01-05', 2025, 200, 'Cash'),
    (1012, '2025-01-05', 2025, 100, 'Debit'),
    (1013, '2025-01-05', 2025, 200, 'Credit'),
    (1014, '2025-01-05', 2025, 200, 'Cash'),
    (1015, '2025-01-05', 2025, 200, 'Debit'),
    (1016, '2025-01-05', 2025, 100, 'Credit'),
    (1017, '2025-01-05', 2025, 100, 'Cash'),
    (1018, '2025-01-05', 2025, 50.0, 'Cash'),
    (1019, '2025-01-05', 2025, 100.0, 'Cash');

-- 2026 membership fees
INSERT INTO Payment (MemberNo, PaymentDate, MembershipYear, Amount, Method)
VALUES
    (1001, '2026-01-05', 2026, 200, 'Credit'),
    (1002, '2026-01-05', 2026, 200, 'Cash'),
    (1003, '2025-12-20', 2026, 200, 'Debit'),
    (1004, '2026-01-05', 2026, 200, 'Credit'),
    (1005, '2026-01-05', 2026, 200, 'Cash'),
    (1006, '2026-01-05', 2026, 100, 'Debit'),
    (1007, '2026-01-05', 2026, 200, 'Credit'),
    (1008, '2026-01-05', 2026, 200, 'Cash'),
    (1009, '2026-01-05', 2026, 200, 'Debit'),
    (1010, '2026-01-05', 2026, 200, 'Credit'),
    (1011, '2026-01-05', 2026, 200, 'Cash'),
    (1012, '2026-01-05', 2026, 100, 'Debit'),
    (1013, '2026-01-05', 2026, 200, 'Credit'),
    (1014, '2026-01-05', 2026, 200, 'Cash'),
    (1015, '2026-01-05', 2026, 200, 'Debit'),
    (1016, '2026-01-05', 2026, 100, 'Credit'),
    (1017, '2026-01-05', 2026, 100, 'Cash');


-- =====================================================================
-- 12. NBA GAMES AND PLAYER PARTICIPATION
-- =====================================================================
-- Fictional results, not actual NBA records. Five distinct Montreal members
-- won at least one game (Q11), with different win counts and one Laval loss-only player.
-- These five Montreal players were minors on joining but are now adults (Q17).
INSERT INTO NBAGame (GameID, GameDate, GameLocation, TeamOne, TeamTwo, TeamOneScore, TeamTwoScore)
VALUES
    (1, '2026-02-10', 'Toronto', 'Toronto Raptors', 'Boston Celtics', 110, 101),
    (2, '2026-03-15', 'Boston', 'Boston Celtics', 'Toronto Raptors', 98, 105),
    (3, '2026-04-12', 'Chicago', 'Chicago Bulls', 'Toronto Raptors', 112, 100),
    (4, '2026-05-05', 'Toronto', 'Toronto Raptors', 'New York Knicks', 109, 99),
    (5, '2026-05-12', 'New York', 'New York Knicks', 'Toronto Raptors', 115, 102);

INSERT INTO NBAPlay (GameID, MemberNo, TeamPlayedFor, PlayerScore, PerformanceDetails)
VALUES
    (1, 1001, 'Toronto Raptors', 18, '8 rebounds, 5 assists'),
    (1, 1002, 'Toronto Raptors', 12, '4 assists'),
    (1, 1003, 'Toronto Raptors', 15, '6 rebounds'),
    (1, 1004, 'Toronto Raptors', 10, '3 steals'),
    (1, 1005, 'Toronto Raptors', 9, '4 rebounds'),
    (2, 1001, 'Toronto Raptors', 21, '7 assists'),
    (2, 1002, 'Toronto Raptors', 14, '5 rebounds'),
    (2, 1003, 'Toronto Raptors', 11, '3 assists'),
    (3, 1001, 'Toronto Raptors', 17, '5 rebounds'),
    (3, 1005, 'Toronto Raptors', 13, '3 assists'),
    (3, 1007, 'Toronto Raptors', 8, '2 steals'),
    (4, 1001, 'Toronto Raptors', 23, '8 assists'),
    (4, 1002, 'Toronto Raptors', 16, '6 rebounds'),
    (5, 1004, 'Toronto Raptors', 15, '4 assists');


-- =====================================================================
-- 13. TEAMS
-- =====================================================================
-- Team IDs stay constant; formations are specific to each session.
INSERT INTO Team (TeamID, TeamName, LocationID)
VALUES
    (1, 'Montreal Falcons', 1),
    (2, 'Laval Lynx', 2),
    (3, 'Longueuil Owls', 3);


-- =====================================================================
-- 14. HISTORICAL SESSIONS, FORMATIONS AND PLAYER ASSIGNMENTS
-- =====================================================================
-- The current triggers reject past Session INSERTs. MySQL session timestamp
-- lets this connection simulate the original date and use the real lifecycle:
-- Scheduled -> InProgress -> record both scores -> Completed.
-- No server clock, trigger, or other connection is changed.
-- Reference: https://dev.mysql.com/doc/refman/8.0/en/server-system-variables.html#sysvar_timestamp
-- 2025 training: Emma was still in Longueuil; Jade was still in Montreal.
-- Session 1: 2025-07-21 10:00:00 - Training
SET SESSION timestamp = UNIX_TIMESTAMP('2025-07-21 10:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (1, '2025-07-21', '10:00:00', 'Training', '300 Demo Arena Road, Longueuil, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (1, 3, 1, 12, NULL),
    (2, 1, 1, 10, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (1, 1001, 'Point Guard'),
    (1, 1012, 'Shooting Guard'),
    (1, 1013, 'Small Forward'),
    (1, 1014, 'Power Forward'),
    (1, 1015, 'Center');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (2, 1011, 'Point Guard'),
    (2, 1002, 'Shooting Guard'),
    (2, 1003, 'Small Forward'),
    (2, 1004, 'Power Forward'),
    (2, 1005, 'Center');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 1;
UPDATE TeamFormation SET Score = 58 WHERE FormationID = 1;
UPDATE TeamFormation SET Score = 54 WHERE FormationID = 2;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 1;

-- Five 2026 games rotate the five roles for both teams (Q19).
-- Two games on July 21 start four hours apart (Q16).
-- Laval players have no training assignments (Q18).
-- Session 2: 2026-07-21 10:00:00 - Game
SET SESSION timestamp = UNIX_TIMESTAMP('2026-07-21 10:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (2, '2026-07-21', '10:00:00', 'Game', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (3, 1, 2, 10, NULL),
    (4, 2, 2, 11, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (3, 1001, 'Point Guard'),
    (3, 1002, 'Shooting Guard'),
    (3, 1003, 'Small Forward'),
    (3, 1004, 'Power Forward'),
    (3, 1005, 'Center');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (4, 1006, 'Point Guard'),
    (4, 1007, 'Shooting Guard'),
    (4, 1008, 'Small Forward'),
    (4, 1009, 'Power Forward'),
    (4, 1010, 'Center');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 2;
UPDATE TeamFormation SET Score = 70 WHERE FormationID = 3;
UPDATE TeamFormation SET Score = 66 WHERE FormationID = 4;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 2;

-- Session 3: 2026-07-21 14:00:00 - Game
SET SESSION timestamp = UNIX_TIMESTAMP('2026-07-21 14:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (3, '2026-07-21', '14:00:00', 'Game', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (5, 1, 3, 10, NULL),
    (6, 2, 3, 11, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (5, 1001, 'Shooting Guard'),
    (5, 1002, 'Small Forward'),
    (5, 1003, 'Power Forward'),
    (5, 1004, 'Center'),
    (5, 1005, 'Point Guard');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (6, 1006, 'Shooting Guard'),
    (6, 1007, 'Small Forward'),
    (6, 1008, 'Power Forward'),
    (6, 1009, 'Center'),
    (6, 1010, 'Point Guard');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 3;
UPDATE TeamFormation SET Score = 72 WHERE FormationID = 5;
UPDATE TeamFormation SET Score = 69 WHERE FormationID = 6;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 3;

-- Session 4: 2026-07-23 10:00:00 - Game
SET SESSION timestamp = UNIX_TIMESTAMP('2026-07-23 10:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (4, '2026-07-23', '10:00:00', 'Game', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (7, 1, 4, 10, NULL),
    (8, 2, 4, 11, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (7, 1001, 'Small Forward'),
    (7, 1002, 'Power Forward'),
    (7, 1003, 'Center'),
    (7, 1004, 'Point Guard'),
    (7, 1005, 'Shooting Guard');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (8, 1006, 'Small Forward'),
    (8, 1007, 'Power Forward'),
    (8, 1008, 'Center'),
    (8, 1009, 'Point Guard'),
    (8, 1010, 'Shooting Guard');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 4;
UPDATE TeamFormation SET Score = 74 WHERE FormationID = 7;
UPDATE TeamFormation SET Score = 72 WHERE FormationID = 8;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 4;

-- Session 5: 2026-07-25 10:00:00 - Game
SET SESSION timestamp = UNIX_TIMESTAMP('2026-07-25 10:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (5, '2026-07-25', '10:00:00', 'Game', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (9, 1, 5, 10, NULL),
    (10, 2, 5, 11, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (9, 1001, 'Power Forward'),
    (9, 1002, 'Center'),
    (9, 1003, 'Point Guard'),
    (9, 1004, 'Shooting Guard'),
    (9, 1005, 'Small Forward');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (10, 1006, 'Power Forward'),
    (10, 1007, 'Center'),
    (10, 1008, 'Point Guard'),
    (10, 1009, 'Shooting Guard'),
    (10, 1010, 'Small Forward');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 5;
UPDATE TeamFormation SET Score = 76 WHERE FormationID = 9;
UPDATE TeamFormation SET Score = 75 WHERE FormationID = 10;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 5;

-- Session 6: 2026-07-27 10:00:00 - Game
SET SESSION timestamp = UNIX_TIMESTAMP('2026-07-27 10:00:00');
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (6, '2026-07-27', '10:00:00', 'Game', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (11, 1, 6, 10, NULL),
    (12, 2, 6, 11, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (11, 1001, 'Center'),
    (11, 1002, 'Point Guard'),
    (11, 1003, 'Shooting Guard'),
    (11, 1004, 'Small Forward'),
    (11, 1005, 'Power Forward');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (12, 1006, 'Center'),
    (12, 1007, 'Point Guard'),
    (12, 1008, 'Shooting Guard'),
    (12, 1009, 'Small Forward'),
    (12, 1010, 'Power Forward');

UPDATE Session SET Status = 'InProgress' WHERE SessionID = 6;
UPDATE TeamFormation SET Score = 78 WHERE FormationID = 11;
UPDATE TeamFormation SET Score = 78 WHERE FormationID = 12;
UPDATE Session SET Status = 'Completed' WHERE SessionID = 6;

SET SESSION timestamp = DEFAULT;


-- =====================================================================
-- 15. UPCOMING SCHEDULED SESSION
-- =====================================================================
-- Next calendar week: Wednesday, 18:00, for a weekly Sunday email demo (Q22).
-- All participants are eligible for the intended December 2026 demo.
-- The session remains Scheduled, and scores are NULL, so CRUD is still possible.
SET @next_wednesday = DATE_ADD(CURDATE(), INTERVAL (9 - WEEKDAY(CURDATE())) DAY);

INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (7, @next_wednesday, '18:00:00', 'Training', '100 Demo Arena Road, Montreal, QC', 'Scheduled');

INSERT INTO TeamFormation (FormationID, TeamID, SessionID, HeadCoachID, Score)
VALUES
    (13, 1, 7, 10, NULL),
    (14, 3, 7, 12, NULL);

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (13, 1001, 'Point Guard'),
    (13, 1002, 'Shooting Guard'),
    (13, 1003, 'Small Forward'),
    (13, 1004, 'Power Forward'),
    (13, 1005, 'Center');

INSERT INTO PlayerAssignment (FormationID, MemberNo, Position)
VALUES
    (14, 1011, 'Point Guard'),
    (14, 1012, 'Shooting Guard'),
    (14, 1013, 'Small Forward'),
    (14, 1014, 'Power Forward'),
    (14, 1015, 'Center');

-- =====================================================================================================================
-- created for question 6
INSERT INTO Person (personid, firstname, lastname, dob, ssn, medcardno, phonenumber, emailaddress, street, postalcode)
VALUES
    (220, 'nafiz', 'karim', '2003-11-26', '000-000-047', 'test-047','579-421-63','sad@gmail.com', 'test street', 'H2X 1Y4');

INSERT INTO Person (personid, firstname, lastname, dob, ssn, medcardno, phonenumber, emailaddress, street, postalcode)
VALUES
    (221, 'nafiz1', 'karim1', '2003-11-26', '000-000-048', 'test-048','579-421-63','sad@gmail.com', 'test street', 'H2X 1Y4');

INSERT INTO ClubMember (MemberNo, PersonID, DateJoined, Gender)
VALUES
    (1020, 220, CURDATE(), 'Male');

INSERT INTO ClubMember (MemberNo, PersonID, DateJoined, Gender)
VALUES
    (1021, 221, CURDATE(), 'Male');

INSERT INTO Team (TeamID, TeamName, LocationID)
VALUES
    (4, 'Q6 team', 1),
    (5, 'Q6 team', 2);

INSERT INTO MemberLocation (MemberNo, LocationID, StartDate, EndDate)
VALUES
    (1020, 1, curdate(), NULL);

INSERT INTO MemberLocation (MemberNo, LocationID, StartDate, EndDate)
VALUES
    (1021, 2, curdate(), NULL);

SET @dummy_date_question7_same_day_next_week = DATE_ADD(curdate(), INTERVAL (9 - WEEKDAY(CURDATE())) DAY);
INSERT INTO Session (SessionID, SessionDate, SessionStartTime, SessionType, Address, Status)
VALUES
    (8, @dummy_date_question7_same_day_next_week, '18:00:00', 'Training', 'Dummy address', 'Scheduled'),
    (9, @dummy_date_question7_same_day_next_week, '19:00:00', 'Training', 'Same dummy address', 'Scheduled');

-- they must pay their fees brush
-- Pay membership fees to make both players active.
INSERT INTO Payment
    (MemberNo, PaymentDate, MembershipYear, Amount, Method)
VALUES
    (1020, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash'),
    (1021, CURDATE(), YEAR(CURDATE()), 200.00, 'Cash');

-- =====================================================================================================================

-- =====================================================================
-- 16. COMMIT AND QUERY DEMO GUIDE
-- =====================================================================
-- No EmailLog table was supplied. Q22 email logs must be generated by the
-- application once its actual log schema is available; do not invent a table here.
COMMIT;

-- Q1-Q7 : Use the seeded records as reference data for CRUD/payment tests.
--         Create fresh temporary records for destructive tests; completed
--         sessions and their formations are intentionally immutable.
-- Q8    : 1006, 1012, 1016, 1017, 1018 tie at 185 cm.
-- Q9    : 1003, 1004, 1007, 1009, 1010, 1013, 1014, 1015, 1016,
--         1017, 1018, 1019 do not have Basketball as a hobby.
-- Q10   : All five locations have more girls than boys (all current members).
-- Q11   : Montreal qualifies: NBA winners 1001-1005; other locations do not.
-- Q12   : Family persons 111-115 have never been associated with any member.
-- Q13   : Member 1001 has five historical location periods, with one training
--         at Longueuil and five games at Montreal.
-- Q14   : Six NBA participants (1001-1005 and 1007), including one loss-only.
-- Q15   : Five locations, mixed personnel mandates, active/inactive categories.
--         Branch managers use Position='Manager'; Head uses 'General Manager'.
-- Q16   : Montreal/Laval, 2026-07-21 through 2026-07-31: two games on July 21.
-- Q17   : Family persons 101-105, if historical sole guardians are included.
--         A current-only or explicit Primary filter needs a design decision.
-- Q18   : Laval players 1006-1010 have games but no training assignments.
-- Q19   : 2026-07-21 through 2026-07-31: ten players cover all five roles.
-- Q20-21: Existing triggers remain installed; run rejection tests separately.
-- Q22   : Scheduled session 7 has ten recipients for email generation.
--         No email-log schema was attached; no dummy email logs are inserted.
-- =====================================================================
-- End of dummy data. Expected: 5 locations, 12 personnel, 15 family members,
-- 19 club members, 3 teams, 7 sessions, 14 formations, 70 player assignments.
-- =====================================================================
