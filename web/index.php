<?php
declare(strict_types=1);
require __DIR__ . '/bootstrap.php';
require __DIR__ . '/records.php';
require __DIR__ . '/notifications.php';

session_set_cookie_params([
    'httponly'=>true, 'samesite'=>'Lax',
    'secure'=>!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off',
]);
session_start();
header('Cache-Control: no-store');
header('X-Content-Type-Options: nosniff');
header('Content-Security-Policy: default-src \'self\'; frame-ancestors \'none\'; base-uri \'none\'; form-action \'self\'');
$_SESSION['csrf'] = $_SESSION['csrf'] ?? bin2hex(random_bytes(32));
$resources = catalog();
$reports = [
    8=>'Tallest minor members', 9=>'Members without basketball as a hobby', 10=>'Locations with more girls than boys',
    11=>'Locations with five NBA winners', 12=>'Families without member associations', 13=>'Member history',
    14=>'NBA participants', 15=>'Club-wide location report', 16=>'Multiple games on the same day',
    17=>'Primary guardians of NBA participants', 18=>'Game players with no training assignments',
    19=>'Members assigned to all five positions',
];
$page = $_GET['page'] ?? 'overview';
$table = $_GET['table'] ?? 'ClubMember';
if (!isset($resources[$table])) { $table = 'ClubMember'; }
$report = (int)($_GET['report'] ?? 15);
if (!isset($reports[$report])) { $report = 15; }
$flash = $_SESSION['flash'] ?? '';
unset($_SESSION['flash']);
$error = '';
$db = null;
$authorized = false;
$bootstrapComplete = false;
try {
    $config = settings();
    if (strlen((string)($config['app_key'] ?? '')) < 12) {
        throw new RuntimeException('Set an app access key of at least 12 characters in the private config.');
    }
    $keyHash = hash('sha256', $config['app_key']);
    if ($_SERVER['REQUEST_METHOD'] === 'POST') {
        if (!hash_equals($_SESSION['csrf'], (string)($_POST['csrf'] ?? ''))) {
            throw new RuntimeException('The form expired. Reload the page and try again.');
        }
        if (isset($_POST['login'])) {
            if (!hash_equals($config['app_key'], (string)($_POST['access_key'] ?? ''))) {
                throw new RuntimeException('Incorrect app access key.');
            }
            session_regenerate_id(true);
            $_SESSION['login'] = $keyHash;
            header('Location: ?page=overview', true, 303);
            exit;
        }
        if (isset($_POST['logout'])) {
            session_destroy();
            header('Location: ?', true, 303);
            exit;
        }
    }
    $authorized = hash_equals($keyHash, $_SESSION['login'] ?? '');
    if ($authorized) {
        $db = connection($config);
        $bootstrapComplete = true;
        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            if ($page === 'records') {
                saveRecord($db, $table, $_POST);
                $_SESSION['flash'] = 'Record saved.';
                header('Location: ?page=records&table=' . rawurlencode($table), true, 303);
                exit;
            }
            if ($page === 'mail') {
                [$from,$to] = dateRange($_POST);
                $count = generateNotifications($db, $config, $from, $to, false);
                $_SESSION['flash'] = "$count new email previews generated.";
                header('Location: ?page=mail&from=' . $from->format('Y-m-d') . '&to=' . $to->format('Y-m-d'), true, 303);
                exit;
            }
        }
    }
} catch (Throwable $exception) {
    $error = readableError($exception, $bootstrapComplete);
    if ($bootstrapComplete && $page === 'records' && isset($_POST['operation'])) {
        if ($_POST['operation'] === 'create') { $_GET['new'] = '1'; }
        else { $_GET['edit'] = '1'; $_GET['key'] = $_POST['key'] ?? []; }
    }
}

function readableError(Throwable $error, bool $connected = true): string
{
    if (!$error instanceof PDOException) { return $error->getMessage(); }
    if (!$connected) { return 'MySQL connection failed. Check the private configuration and the ENCS network or VPN.'; }
    if ($error->getCode() === '45000') { return $error->errorInfo[2] ?? 'The database rejected this change.'; }
    if (PHP_SAPI === 'cli-server' && ($_SERVER['REMOTE_ADDR'] ?? '') === '127.0.0.1') {
        return 'MySQL error ' . $error->getCode() . ': ' .
            ($error->errorInfo[2] ?? 'No additional details.');
    }
    if ($error->getCode() === '23000') { return 'This change conflicts with an existing or required record. Check duplicate values and related records.'; }
    return 'The database could not complete this request. Check schema, migrations, and server logs.';
}

function dateRange(array $input): array
{
    $dates = [];
    foreach (['from','to'] as $name) {
        $value = (string)($input[$name] ?? '');
        $date = DateTimeImmutable::createFromFormat('!Y-m-d', $value);
        if (!$date || $date->format('Y-m-d') !== $value) {
            throw new InvalidArgumentException('Enter valid start and end dates.');
        }
        $dates[] = $date;
    }
    if ($dates[0] > $dates[1]) { throw new InvalidArgumentException('The end date must be on or after the start date.'); }
    return $dates;
}

function csrf(): void
{
    echo '<input type="hidden" name="csrf" value="' . e($_SESSION['csrf']) . '">';
}

function selectField(string $label, string $name, array $options, $value = '', bool $required = true): void
{
    echo '<label>' . e($label) . '<select name="' . e($name) . '"' . ($required ? ' required' : '') . '>';
    echo '<option value="">Choose ' . e(strtolower($label)) . '</option>';
    foreach ($options as $key=>$text) {
        echo '<option value="' . e($key) . '"' . ((string)$value === (string)$key ? ' selected' : '') . '>' . e($text) . '</option>';
    }
    echo '</select></label>';
}

function inputField(string $label, string $name, $value = '', string $type = 'text', bool $required = true, string $attributes = ''): void
{
    echo '<label>' . e($label) . '<input type="' . e($type) . '" name="' . e($name) . '" value="' .
        e($value) . '"' . ($required ? ' required' : '') . ' ' . $attributes . '></label>';
}

function recordFields(PDO $db, array $columns, string $prefix, array $values, bool $create, array $skip): void
{
    foreach ($columns as $column) {
        $field = $column['Field'];
        $kind = $column['Type'];
        if (in_array($field, $skip, true) || strpos($column['Extra'], 'auto_increment') !== false) { continue; }
        $name = $prefix . '[' . $field . ']';
        $value = $values[$field] ?? $column['Default'];
        $required = $column['Null'] === 'NO' && $column['Default'] === null;
        $choices = options($db, $field);
        if (strpos($kind, 'enum(') === 0) {
            preg_match_all("/'([^']+)'/", $kind, $matches);
            $choices = array_combine($matches[1], $matches[1]);
        }
        if ($choices) {
            selectField($field, $name, $choices, $value, $required || strpos($kind, 'enum(') === 0);
        } else {
            $type = strpos($kind, 'datetime') === 0 ? 'datetime-local' :
                (strpos($kind, 'date') === 0 ? 'date' : (strpos($kind, 'time') === 0 ? 'time' :
                    (preg_match('/int|decimal|year/', $kind) ? 'number' : ($field === 'EmailAddress' ? 'email' : 'text'))));
            $attrs = strpos($kind, 'decimal') === 0 ? 'step="any"' : ($type === 'time' ? 'step="1"' : '');
            inputField($field, $name, $value, $type, $required, $attrs);
        }
    }
}

function grid(array $data, ?callable $action = null): void
{
    if (!$data) { echo '<div class="empty">No records match this view.</div>'; return; }
    echo '<div class="scroll"><table><thead><tr>';
    foreach (array_keys($data[0]) as $column) {
        echo '<th>' . e(preg_replace('/(?<=[a-z])(?=[A-Z])/', ' ', $column)) . '</th>';
    }
    if ($action) { echo '<th>Actions</th>'; }
    echo '</tr></thead><tbody>';
    foreach ($data as $row) {
        echo '<tr>';
        foreach ($row as $value) { echo '<td>' . ($value === null ? '<span class="muted">—</span>' : e($value)) . '</td>'; }
        if ($action) { echo '<td>'; $action($row); echo '</td>'; }
        echo '</tr>';
    }
    echo '</tbody></table></div>';
}

function renderReport(PDO $db, int $id, array $reports): void
{
    $from = $_GET['from'] ?? '2026-07-21';
    $to = $_GET['to'] ?? '2026-07-31';
    $member = $_GET['member'] ?? '1001';
    $location = $_GET['location'] ?? 'Montreal Head';
    echo '<form class="filters" method="get"><input type="hidden" name="page" value="reports">';
    $choices = [];
    foreach ($reports as $n=>$label) { $choices[$n] = "Q$n · $label"; }
    selectField('Report', 'report', $choices, $id);
    if ($id === 13) { selectField('Member', 'member', options($db, 'MemberNo'), $member); }
    if ($id === 16) {
        $locations = array_values(options($db, 'LocationID'));
        selectField('Location', 'location', array_combine($locations, $locations) ?: [], $location);
    }
    if (in_array($id, [16,19], true)) {
        inputField('Start date','from',$from,'date');
        inputField('End date','to',$to,'date');
    }
    echo '<button>Run report</button></form>';
    $params = [];
    if ($id === 13) { $params = [$member,$member,$member]; }
    if ($id === 16 || $id === 19) {
        dateRange(['from'=>$from,'to'=>$to]);
        $params = $id === 16 ? [$location,$from,$to] : [$from,$to];
    }
    $result = rows($db, file_get_contents(__DIR__ . "/reports/$id.sql"), $params);
    echo '<div class="panel-head"><h2>' . e($reports[$id]) . '</h2><span>' . count($result) . ' rows</span></div>';
    grid($result);
}

function renderRecords(PDO $db, string $table, array $resources): void
{
    $cols = columns($db, $table);
    $keys = keys($cols);
    $link = '?page=records&table=' . rawurlencode($table);
    $personTable = in_array($table, ['ClubMember','Personnel','FamilyMember'], true);
    $edit = isset($_GET['edit']) && is_array($_GET['key'] ?? null);
    $add = isset($_GET['new']);
    $values = [];
    echo '<form class="filters" method="get"><input type="hidden" name="page" value="records">';
    selectField('Records', 'table', $resources, $table);
    echo '<button class="secondary">Open</button><a class="button" href="' . e($link) . '&amp;new=1">+ Add record</a></form>';
    if ($edit) {
        $old = array_map(function ($key) { return $_GET['key'][$key] ?? null; }, $keys);
        $values = rows($db, 'SELECT * FROM ' . ident($table) . ' WHERE ' . whereKey($keys), $old)[0] ?? [];
        if (!$values) { throw new RuntimeException('This record no longer exists.'); }
    }
    if ($edit || $add) {
        echo '<section class="form-panel"><h2>' . ($edit ? 'Edit record' : 'Add record') . '</h2><form method="post" action="' . e($link) . '">';
        csrf();
        echo '<input type="hidden" name="operation" value="' . ($edit ? 'update' : 'create') . '">';
        foreach ($keys as $key) {
            if ($edit) { echo '<input type="hidden" name="key[' . e($key) . ']" value="' . e($values[$key]) . '">'; }
        }
        echo '<div class="fields">';
        if ($personTable) {
            $person = $edit ? rows($db, 'SELECT * FROM Person WHERE PersonID = ?', [$values['PersonID']])[0] : [];
            recordFields($db, columns($db,'Person'), 'person', $person, !$edit, ['PersonID']);
        }
        recordFields($db, $cols, 'field', $values, !$edit, $personTable ? ['PersonID'] : []);
        if ($add && $personTable) {
            selectField('Location','location',options($db,'LocationID'));
            if ($table !== 'ClubMember') { inputField('Start date','start',date('Y-m-d'),'date'); }
            if ($table === 'Personnel') {
                $roles = ['General Manager','Deputy Manager','Treasurer','Secretary','Administrator','Manager','Other'];
                selectField('Location position','position',array_combine($roles,$roles),'Other');
            }
            if ($table === 'ClubMember') {
                selectField('Primary guardian for minors','guardian',options($db,'FamilyPersonID'),'',false);
                $relationships = ['Father','Mother','Grandfather','Grandmother','Tutor','Partner','Friend','Other'];
                selectField('Guardian relationship','relationship',array_combine($relationships,$relationships),'Other');
                inputField('Height in cm','height','','number',true,'step="0.1" min="0.1"');
                inputField('Weight in kg','weight','','number',true,'step="0.1" min="0.1"');
            }
        }
        if ($add && $table === 'Location') { inputField('Phone','phone','','tel',false); }
        echo '</div><div class="actions"><button>Save record</button><a href="' . e($link) . '">Cancel</a></div></form>';
        if ($edit) {
            echo '<details class="delete"><summary>Delete this record</summary><form method="post" action="' . e($link) . '">';
            csrf();
            foreach ($keys as $key) {
                echo '<input type="hidden" name="key[' . e($key) . ']" value="' . e($values[$key]) . '">';
            }
            echo '<input type="hidden" name="operation" value="delete"><button class="danger">Confirm deletion</button></form></details>';
        }
        echo '</section>';
    }
    $order = implode(', ', array_map(function ($key) { return 'r.' . ident($key); }, $keys));
    $offset = max(0, (int)($_GET['offset'] ?? 0));
    $data = rows($db, listRecordSql($table) . ' ORDER BY ' . $order . ' LIMIT 51 OFFSET ' . $offset);
    $more = count($data) > 50;
    grid(array_slice($data, 0, 50), function ($row) use ($keys,$link) {
        $key = array_intersect_key($row, array_flip($keys));
        echo '<a class="edit" href="' . e($link . '&' . http_build_query(['edit'=>1,'key'=>$key])) . '">Edit →</a>';
    });
    if ($offset || $more) {
        echo '<div class="actions">';
        if ($offset) { echo '<a href="' . e($link . '&offset=' . max(0,$offset - 50)) . '">← Previous</a>'; }
        if ($more) { echo '<a href="' . e($link . '&offset=' . ($offset + 50)) . '">Next →</a>'; }
        echo '</div>';
    }
}

function renderMail(PDO $db): void
{
    $next = new DateTimeImmutable('next monday');
    $start = $_GET['from'] ?? $next->format('Y-m-d');
    $end = $_GET['to'] ?? $next->modify('+6 days')->format('Y-m-d');
    echo '<p class="muted">Generate and log session messages for the demo. The Sunday job handles live delivery.</p>';
    echo '<form method="post" class="filters">';
    csrf();
    inputField('Start date','from',$start,'date');
    inputField('End date','to',$end,'date');
    echo '<button>Generate email previews</button></form>';
    grid(rows($db, 'SELECT GeneratedAt, SenderLocation, Receiver, Subject, BodyPreview, DeliveryStatus FROM EmailLog ORDER BY EmailID DESC LIMIT 100'));
}

function renderIntegrity(PDO $db): void
{
    echo '<p class="muted">For the conflict demo, open Player assignments and try assigning the same member to two same-day sessions less than three hours apart. The database should reject the second assignment.</p>';
    echo '<div class="panel-head"><h2>Installed triggers</h2></div>';
    $triggers = rows($db, 'SHOW TRIGGERS');
    foreach ($triggers as $trigger) {
        echo '<details><summary>' . e($trigger['Trigger']) . ' <span class="muted">' .
            e($trigger['Timing'] . ' ' . $trigger['Event'] . ' · ' . $trigger['Table']) . '</span></summary><pre>' . e($trigger['Statement']) . '</pre></details>';
    }
}

function renderOverview(PDO $db): void
{
    $stats = [
        ['Locations','Location','Across the club'],
        ['Club members','ClubMember','Registered players'],
        ['Personnel','Personnel','Staff and volunteers'],
        ['Team formations','TeamFormation','Game and training lineups'],
    ];
    echo '<div class="metrics">';
    foreach ($stats as [$label,$table,$caption]) {
        $number = rows($db, 'SELECT COUNT(*) AS Total FROM ' . ident($table))[0]['Total'];
        echo '<a class="metric" href="?page=records&amp;table=' . e($table) . '"><span>' . e($label) . '</span><strong>' .
            e($number) . '</strong><small>' . e($caption) . '</small></a>';
    }
    echo '</div><section class="panel"><div class="panel-head"><h2>Annual measurements due</h2><a href="?page=records&amp;table=MemberMeasurement">Record measurement →</a></div>';
    grid(rows($db, 'SELECT * FROM v_MeasurementsDue ORDER BY LastMeasurement LIMIT 8'));
    echo '</section><section class="panel"><div class="panel-head"><h2>Upcoming sessions</h2><a href="?page=records&amp;table=Session">View schedule →</a></div>';
    grid(rows($db, "SELECT SessionDate, SessionStartTime, SessionType, Address FROM `Session`
        WHERE Status='Scheduled' AND SessionDate >= CURDATE() ORDER BY SessionDate,SessionStartTime LIMIT 8"));
    echo '</section>';
}

$titles = ['overview'=>'Club overview', 'records'=>$resources[$table], 'reports'=>'Club reports',
    'mail'=>'Session notifications', 'integrity'=>'Database integrity'];
$title = $titles[$page] ?? $titles['overview'];
?>
<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($title) ?> · Country Basketball Club</title><link rel="stylesheet" href="assets/club.css"></head>
<body>
<?php if (!$authorized): ?>
<main class="login">
    <div class="brand"><span class="ball"></span><div>Country Basketball<small>Club System</small></div></div>
    <h1>Club workspace</h1>
    <?php if ($error): ?><p class="alert" role="alert"><?= e($error) ?></p><?php endif; ?>
    <form method="post"><?php csrf(); ?><input type="hidden" name="login" value="1">
        <?php inputField('Team access key','access_key','','password'); ?><button>Open workspace</button>
    </form>
</main>
<?php else: ?>
<div class="layout">
<aside>
    <a class="brand" href="?page=overview"><span class="ball"></span><span>Country Basketball<small>Club System</small></span></a>
    <nav aria-label="Workspace">
    <?php foreach (['overview'=>'Overview','records'=>'Records','reports'=>'Reports','mail'=>'Notifications','integrity'=>'Integrity'] as $id=>$label): ?>
        <a href="?page=<?= e($id) ?>" <?= $page === $id ? 'aria-current="page"' : '' ?>><?= e($label) ?></a>
    <?php endforeach; ?>
    </nav>
    <form method="post"><?php csrf(); ?><button class="secondary" name="logout" value="1">Sign out</button></form>
</aside>
<main>
    <header class="hero"><div><h1><?= e($title) ?></h1><p><?= e([
        'overview'=>'Membership, teams and the schedule in one place.',
        'records'=>'Manage club records and their history.',
        'reports'=>'Run the operational reports for the club.',
        'mail'=>'Generate session messages and review their logs.',
        'integrity'=>'Review database rules and demonstrate rejected changes.',
    ][$page] ?? 'Country Basketball Club System') ?></p></div><div class="court" aria-hidden="true"><i></i></div></header>
    <?php if ($flash): ?><p class="success" role="status"><?= e($flash) ?></p><?php endif; ?>
    <?php if ($error): ?><p class="alert" role="alert"><?= e($error) ?></p><?php endif; ?>
    <?php if ($db): ?>
        <?php
        try {
            if ($page === 'records') { renderRecords($db, $table, $resources); }
            elseif ($page === 'reports') { renderReport($db, $report, $reports); }
            elseif ($page === 'mail') { renderMail($db); }
            elseif ($page === 'integrity') { renderIntegrity($db); }
            else { renderOverview($db); }
        } catch (Throwable $exception) {
            echo '<p class="alert" role="alert">' . e(readableError($exception)) . '</p>';
        }
        ?>
    <?php endif; ?>
</main>
</div>
<?php endif; ?>
</body></html>
