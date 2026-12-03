<?php
declare(strict_types=1);
date_default_timezone_set('America/Toronto');

function settings(): array
{
    $path = getenv('CBCS_CONFIG') ?: dirname(__DIR__) . '/config.local.php';
    if (!is_file($path)) {
        throw new RuntimeException('Create config.local.php from config.example.php before starting the app.');
    }
    return require $path;
}

function connection(array $config): PDO
{
    $dsn = sprintf(
        'mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4',
        $config['host'],
        $config['port'],
        $config['database']
    );

    $multiStatementsOption = defined('Pdo\\Mysql::ATTR_MULTI_STATEMENTS')
        ? constant('Pdo\\Mysql::ATTR_MULTI_STATEMENTS')
        : PDO::MYSQL_ATTR_MULTI_STATEMENTS;

    $db = new PDO($dsn, $config['user'], $config['password'], [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
        $multiStatementsOption => false,
    ]);

    $db->exec("SET NAMES utf8mb4 COLLATE utf8mb4_0900_ai_ci");
    return $db;
}

function rows(PDO $db, string $sql, array $params = []): array
{
    $stmt = $db->prepare($sql);
    $stmt->execute($params);
    return $stmt->fetchAll();
}

function e($value): string
{
    return htmlspecialchars((string)$value, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}