<?php
if (PHP_SAPI !== 'cli') { http_response_code(404); exit; }
require dirname(__DIR__) . '/web/bootstrap.php';
require dirname(__DIR__) . '/web/notifications.php';
try {
    $today = new DateTimeImmutable('today');
    if ($today->format('N') !== '7') {
        throw new RuntimeException('The weekly job runs on Sunday in Montreal.');
    }
    $config = settings();
    $count = generateNotifications(connection($config), $config,
        $today->modify('+1 day'), $today->modify('+7 days'), true);
    echo "$count notifications processed. Check EmailLog for delivery submission status.\n";
} catch (Throwable $error) {
    fwrite(STDERR, $error instanceof PDOException ? "Database operation failed.\n" : $error->getMessage() . "\n");
    exit(1);
}
