<?php
function catalog(): array
{
    return [
        'Location'=>'Locations', 'Personnel'=>'Personnel', 'FamilyMember'=>'Families',
        'ClubMember'=>'Club members', 'TeamFormation'=>'Team formations',
        'PlayerAssignment'=>'Player assignments', 'Payment'=>'Payments',
        'Session'=>'Sessions', 'Team'=>'Teams', 'PostalArea'=>'Postal areas',
        'LocationPhone'=>'Location phones', 'PersonnelAssignment'=>'Personnel history',
        'FamilyLocation'=>'Family location history', 'MemberLocation'=>'Member location history',
        'MemberFamily'=>'Guardian relationships', 'MemberMeasurement'=>'Measurements',
        'Hobby'=>'Hobbies', 'MemberHobby'=>'Member hobbies', 'NBAGame'=>'NBA games', 'NBAPlay'=>'NBA appearances',
    ];
}

function ident(string $name): string
{
    return '`' . str_replace('`', '``', $name) . '`';
}

function columns(PDO $db, string $table): array
{
    return rows($db, 'SHOW COLUMNS FROM ' . ident($table));
}

function keys(array $columns): array
{
    return array_column(array_filter($columns, function ($column) {
        return $column['Key'] === 'PRI';
    }), 'Field');
}

function whereKey(array $keys): string
{
    return implode(' AND ', array_map(function ($key) { return ident($key) . ' = ?'; }, $keys));
}

function inputValues(array $columns, array $input, bool $insert): array
{
    $values = [];
    foreach ($columns as $column) {
        $name = $column['Field'];
        if (!array_key_exists($name, $input) || ($insert && strpos($column['Extra'], 'auto_increment') !== false)) {
            continue;
        }
        if (!is_scalar($input[$name])) {
            throw new InvalidArgumentException('Invalid field: ' . $name);
        }
        $value = trim((string)$input[$name]);
        if ($value === '' && $column['Null'] !== 'YES' && $column['Default'] === null) {
            throw new InvalidArgumentException($name . ' is required.');
        }
        $values[$name] = $value === '' ? $column['Default'] : $value;
    }
    return $values;
}

function insertRecord(PDO $db, string $table, array $values): string
{
    $names = implode(', ', array_map('ident', array_keys($values)));
    $marks = implode(', ', array_fill(0, count($values), '?'));
    $db->prepare('INSERT INTO ' . ident($table) . " ($names) VALUES ($marks)")
        ->execute(array_values($values));
    return $db->lastInsertId();
}

function updateRecord(PDO $db, string $table, array $values, array $keys, array $old): void
{
    if (!$values) { return; }
    $set = implode(', ', array_map(function ($key) { return ident($key) . ' = ?'; }, array_keys($values)));
    $db->prepare('UPDATE ' . ident($table) . ' SET ' . $set . ' WHERE ' . whereKey($keys))
        ->execute(array_merge(array_values($values), $old));
}

function checkCapacity(PDO $db): void
{
    $over = rows($db, "SELECT l.Name
        FROM Location l JOIN MemberLocation ml ON ml.LocationID = l.LocationID
        JOIN v_MemberStatus v ON v.MemberNo = ml.MemberNo
        WHERE ml.StartDate <= CURDATE() AND (ml.EndDate IS NULL OR ml.EndDate >= CURDATE())
          AND CAST(v.Status AS BINARY) = 'Active'
        GROUP BY l.LocationID, l.Name, l.MaxCapacity
        HAVING COUNT(DISTINCT ml.MemberNo) > l.MaxCapacity
        LIMIT 1");
    if ($over) {
        throw new InvalidArgumentException($over[0]['Name'] . ' would exceed its active member capacity.');
    }
}

function saveRecord(PDO $db, string $table, array $post): void
{
    $columns = columns($db, $table);
    $keys = keys($columns);
    $mode = $post['operation'] ?? 'create';
    $old = array_map(function ($key) use ($post) { return $post['key'][$key] ?? null; }, $keys);
    $personTable = in_array($table, ['ClubMember','FamilyMember','Personnel'], true);
    $db->beginTransaction();
    try {
        $affectsCapacity = in_array($table, ['ClubMember','MemberLocation','Location','Payment'], true);
        if ($affectsCapacity) {
            // Serialize capacity-affecting writes through the application.
            rows($db, 'SELECT LocationID FROM Location ORDER BY LocationID FOR UPDATE');
        }
        if ($mode === 'delete') {
            $db->prepare('DELETE FROM ' . ident($table) . ' WHERE ' . whereKey($keys))->execute($old);
        } elseif ($mode === 'update') {
            $values = inputValues($columns, $post['field'] ?? [], false);
            if ($personTable) {
                $personId = $table === 'ClubMember'
                    ? (rows($db, 'SELECT PersonID FROM ClubMember WHERE MemberNo = ? FOR UPDATE', $old)[0]['PersonID'] ?? null)
                    : $old[0];
                updateRecord($db, 'Person', inputValues(columns($db, 'Person'), $post['person'] ?? [], false),
                    ['PersonID'], [$personId]);
                unset($values['PersonID']);
            }
            updateRecord($db, $table, $values, $keys, $old);
        } elseif ($mode === 'create') {
            $values = inputValues($columns, $post['field'] ?? [], true);
            if ($personTable) {
                $person = inputValues(columns($db, 'Person'), $post['person'] ?? [], true);
                $values['PersonID'] = insertRecord($db, 'Person', $person);
            }
            if ($table === 'Payment') {
                rows($db, 'SELECT MemberNo FROM ClubMember WHERE MemberNo = ? FOR UPDATE', [$values['MemberNo']]);
            }
            $id = insertRecord($db, $table, $values);
            if ($table === 'Location' && trim($post['phone'] ?? '') !== '') {
                insertRecord($db, 'LocationPhone', ['LocationID'=>$id, 'PhoneNumber'=>trim($post['phone'])]);
            }
            if ($personTable) {
                $location = $post['location'] ?? '';
                $date = $table === 'ClubMember' ? $values['DateJoined'] : ($post['start'] ?? '');
                if ($location === '' || $date === '') {
                    throw new InvalidArgumentException('Choose a location and start date.');
                }
                if ($table === 'ClubMember') {
                    $age = (int)rows($db, 'SELECT TIMESTAMPDIFF(YEAR, ?, ?) AS Age', [$person['DOB'], $date])[0]['Age'];
                    if ($age < 6) { throw new InvalidArgumentException('Members must be at least six when joining.'); }
                    insertRecord($db, 'MemberLocation', ['MemberNo'=>$id,'LocationID'=>$location,'StartDate'=>$date]);
                    if ($age < 17 || ($post['guardian'] ?? '') !== '') {
                        if (empty($post['guardian'])) { throw new InvalidArgumentException('A minor needs a primary guardian.'); }
                        insertRecord($db, 'MemberFamily', [
                            'MemberNo'=>$id, 'FamilyPersonID'=>$post['guardian'],
                            'RelationshipType'=>$post['relationship'] ?? 'Other', 'StartDate'=>$date,
                        ]);
                    }
                    insertRecord($db, 'MemberMeasurement', [
                        'MemberNo'=>$id,'MeasureDate'=>$date,'Height'=>$post['height'] ?? null,'Weight'=>$post['weight'] ?? null,
                    ]);
                } else {
                    $history = ['PersonID'=>$values['PersonID'],'LocationID'=>$location,'StartDate'=>$date];
                    if ($table === 'Personnel') { $history['Position'] = $post['position'] ?? 'Other'; }
                    insertRecord($db, $table === 'Personnel' ? 'PersonnelAssignment' : 'FamilyLocation', $history);
                }
            }
        } else {
            throw new InvalidArgumentException('Unknown operation.');
        }
        if ($affectsCapacity) { checkCapacity($db); }
        $db->commit();
    } catch (Throwable $error) {
        $db->rollBack();
        throw $error;
    }
}

function listRecordSql(string $table): string
{
    $queries = [
        'ClubMember' => 'SELECT r.*, p.FirstName, p.LastName, p.DOB, p.PhoneNumber, TIMESTAMPDIFF(YEAR,p.DOB,CURDATE()) AS Age, v.Status FROM ClubMember r JOIN Person p USING(PersonID) LEFT JOIN v_MemberStatus v USING(MemberNo)',
        'Personnel' => 'SELECT r.*, p.FirstName, p.LastName, p.EmailAddress FROM Personnel r JOIN Person p USING(PersonID)',
        'FamilyMember' => 'SELECT r.*, p.FirstName, p.LastName, p.PhoneNumber FROM FamilyMember r JOIN Person p USING(PersonID)',
        'Location' => "SELECT r.*, a.City, a.Province, (SELECT GROUP_CONCAT(PhoneNumber SEPARATOR ', ') FROM LocationPhone ph WHERE ph.LocationID=r.LocationID) AS Phones FROM Location r JOIN PostalArea a USING(PostalCode)",
        'TeamFormation' => 'SELECT r.*, t.TeamName, s.SessionDate, s.SessionStartTime FROM TeamFormation r JOIN Team t USING(TeamID) JOIN `Session` s USING(SessionID)',
        'PlayerAssignment' => 'SELECT r.*, p.FirstName, p.LastName, t.TeamName, s.SessionDate, s.SessionStartTime FROM PlayerAssignment r JOIN ClubMember c USING(MemberNo) JOIN Person p USING(PersonID) JOIN TeamFormation f USING(FormationID) JOIN Team t USING(TeamID) JOIN `Session` s USING(SessionID)',
        'NBAPlay' => 'SELECT r.* FROM v_NBAPerformance r',
        'Payment' => 'SELECT r.*, p.FirstName, p.LastName, v.RequiredFee, v.TotalPaid AS PaidForYear, v.Donation AS DonationForYear FROM Payment r JOIN ClubMember c USING(MemberNo) JOIN Person p USING(PersonID) LEFT JOIN v_PaymentSummary v ON v.MemberNo=r.MemberNo AND v.MembershipYear=r.MembershipYear',
    ];
    return $queries[$table] ?? ('SELECT r.* FROM ' . ident($table) . ' r');
}

function options(PDO $db, string $field): array
{
    $sources = [
        'LocationID'=>['SELECT LocationID, Name FROM Location ORDER BY Name', 'LocationID', 'Name'],
        'PostalCode'=>['SELECT PostalCode, CONCAT(PostalCode," · ",City) AS Label FROM PostalArea ORDER BY PostalCode','PostalCode','Label'],
        'MemberNo'=>['SELECT c.MemberNo, CONCAT(c.MemberNo," · ",p.FirstName," ",p.LastName) AS Label FROM ClubMember c JOIN Person p USING(PersonID) ORDER BY c.MemberNo','MemberNo','Label'],
        'FamilyPersonID'=>['SELECT f.PersonID, CONCAT(p.FirstName," ",p.LastName) AS Label FROM FamilyMember f JOIN Person p USING(PersonID) ORDER BY p.LastName','PersonID','Label'],
        'HeadCoachID'=>['SELECT r.PersonID, CONCAT(p.FirstName," ",p.LastName) AS Label FROM Personnel r JOIN Person p USING(PersonID) ORDER BY p.LastName','PersonID','Label'],
        'TeamID'=>['SELECT TeamID, TeamName FROM Team ORDER BY TeamName','TeamID','TeamName'],
        'SessionID'=>['SELECT SessionID, CONCAT(SessionDate," ",SessionStartTime," · ",SessionType," · ",Address) AS Label FROM `Session` ORDER BY SessionDate DESC','SessionID','Label'],
        'FormationID'=>['SELECT f.FormationID, CONCAT(t.TeamName," · ",s.SessionDate," ",s.SessionStartTime) AS Label FROM TeamFormation f JOIN Team t USING(TeamID) JOIN `Session` s USING(SessionID) ORDER BY s.SessionDate DESC','FormationID','Label'],
        'HobbyID'=>['SELECT HobbyID, Name FROM Hobby ORDER BY Name','HobbyID','Name'],
        'GameID'=>['SELECT GameID, CONCAT(GameDate," · ",TeamOne," vs ",TeamTwo) AS Label FROM NBAGame ORDER BY GameDate DESC','GameID','Label'],
    ];
    if (!isset($sources[$field])) { return []; }
    [$sql,$key,$label] = $sources[$field];
    return array_column(rows($db, $sql), $label, $key);
}
