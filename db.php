<?php
// db.php - Konfiguracja polaczenia z baza PostgreSQL
$host   = 'localhost';
$port   = '5432';$dbname = 'hotel_db';     // <-- wpisz swoja nazwe bazy z test.php
$user   = 'postgres';$pass   = 'admin';  // <-- wpisz swoje haslo z test.php

try {
    $pdo = new PDO("pgsql:host=$host;port=$port;dbname=$dbname", $user,$pass, [
        PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    ]);
} catch (PDOException $e) {
    die("Błąd połączenia z bazą danych: " . htmlspecialchars($e->getMessage()));
}

// Bezpieczne wyswietlanie tekstu w HTML
function e($wartosc): string {
    return htmlspecialchars((string)($wartosc ?? ''), ENT_QUOTES, 'UTF-8');
}

// Wyciaga czytelny polski komunikat z bledu RAISE EXCEPTION w PostgreSQL
function wyczysc_blad_pg(string $msg): string {
    if (preg_match('/ERROR:\s*(.+?)(?:\n|CONTEXT:|$)/s', $msg,$m)) {
        return trim($m[1]);
    }
    return $msg;
}