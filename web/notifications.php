<?php
function scheduleMessages(PDO $db, DateTimeImmutable $start, DateTimeImmutable $end): array
{
    return rows($db, "SELECT s.SessionID, a.MemberNo, s.SessionDate, s.SessionStartTime,
        s.SessionType, s.Address, a.Position, t.TeamName, l.Name AS SenderLocation,
        player.FirstName, player.LastName, player.EmailAddress AS Receiver,
        coach.FirstName AS CoachFirst, coach.LastName AS CoachLast, coach.EmailAddress AS CoachEmail
        FROM `Session` s JOIN TeamFormation f USING(SessionID)
        JOIN Team t USING(TeamID) JOIN Location l USING(LocationID)
        JOIN PlayerAssignment a USING(FormationID) JOIN ClubMember c USING(MemberNo)
        JOIN Person player ON player.PersonID = c.PersonID
        JOIN Person coach ON coach.PersonID = f.HeadCoachID
        WHERE s.Status = 'Scheduled' AND s.SessionDate BETWEEN ? AND ?
        ORDER BY s.SessionDate, s.SessionStartTime, a.MemberNo",
        [$start->format('Y-m-d'), $end->format('Y-m-d')]);
}

function generateNotifications(PDO $db, array $config, DateTimeImmutable $start, DateTimeImmutable $end, bool $send): int
{
    if ($send && (empty($config['mail_enabled']) || !filter_var($config['mail_from'], FILTER_VALIDATE_EMAIL))) {
        throw new RuntimeException('Enable live mail and set a valid sender in the private config.');
    }
    $count = 0;
    foreach (scheduleMessages($db, $start, $end) as $message) {
        $time = new DateTimeImmutable($message['SessionDate'] . ' ' . $message['SessionStartTime']);
        $type = strtolower($message['SessionType']);
        $subject = preg_replace('/[\r\n]+/', ' ', $message['TeamName']) .
            ' ' . $time->format('l d-F-Y g:i A') . " $type session";
        $body = "Hi {$message['FirstName']} {$message['LastName']},\n" .
            "You are assigned as {$message['Position']} for this $type session.\n" .
            "Date and time: " . $time->format('l d-F-Y g:i A') . "\n" .
            "Coach: {$message['CoachFirst']} {$message['CoachLast']} ({$message['CoachEmail']})\n" .
            "Address: {$message['Address']}";
        $status = $send ? 'Sending' : 'Preview';
        $insert = $db->prepare('INSERT INTO EmailLog
            (SessionID, MemberNo, SenderLocation, Receiver, Subject, BodyPreview, DeliveryStatus)
            VALUES (?, ?, ?, ?, ?, LEFT(?,100), ?)
            ON DUPLICATE KEY UPDATE EmailID = EmailID');
        $key = [$message['SessionID'], $message['MemberNo']];
        $insert->execute(array_merge($key, [$message['SenderLocation'], $message['Receiver'],
            $subject, $body, $status]));
        $claimed = $insert->rowCount() === 1;
        if (!$claimed && $send) {
            $claim = $db->prepare("UPDATE EmailLog SET DeliveryStatus='Sending', GeneratedAt=CURRENT_TIMESTAMP,
                SenderLocation=?, Receiver=?, Subject=?, BodyPreview=LEFT(?,100)
                WHERE SessionID=? AND MemberNo=? AND DeliveryStatus IN ('Preview','Failed')");
            $claim->execute(array_merge([$message['SenderLocation'], $message['Receiver'], $subject, $body], $key));
            $claimed = $claim->rowCount() === 1;
        }
        if (!$claimed) { continue; }
        if ($send) {
            $accepted = filter_var($message['Receiver'], FILTER_VALIDATE_EMAIL)
                && mail($message['Receiver'], $subject, $body,
                    ['From'=>$config['mail_from'], 'Content-Type'=>'text/plain; charset=UTF-8']);
            $db->prepare('UPDATE EmailLog SET DeliveryStatus=? WHERE SessionID=? AND MemberNo=?')
                ->execute(array_merge([$accepted ? 'Submitted' : 'Failed'], $key));
        }
        $count++;
    }
    return $count;
}
