<?php
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
require dirname(__DIR__) . '/web/bootstrap.php';
try {
    $db = connection(settings());
    print_r(rows($db, 'SELECT DATABASE() AS SchemaName, @@hostname AS Server, VERSION() AS Version')[0]);
    echo "Tables and views:\n";
    foreach (rows($db, 'SHOW TABLES') as $row) { echo reset($row) . PHP_EOL; }
    echo "Triggers: " . count(rows($db, 'SHOW TRIGGERS')) . PHP_EOL;
    foreach (['Location','ClubMember','PlayerAssignment','EmailLog'] as $table) {
        echo $table . ': ' . rows($db, "SELECT COUNT(*) AS Total FROM `$table`")[0]['Total'] . PHP_EOL;
    }
} catch (Throwable $error) {
    fwrite(STDERR, $error->getMessage() . PHP_EOL);
    exit(1);
}
