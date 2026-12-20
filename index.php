<?php
session_start();
require_once 'db.php';

$tab = $_GET['tab'] ?? 'rezerwacje';
$dozwolone_taby = ['rezerwacje', 'pokoje', 'goscie', 'uslugi', 'historia'];
if (!in_array($tab, $dozwolone_taby, true)) {
    $tab = 'rezerwacje';
}

// ============================================================================
// OBSLUGA FORMULARZY (WYLACZNIE PRZEZ PROCEDURY SKLADOWANE CALL ...)
// ============================================================================
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $akcja = $_POST['akcja'] ?? '';
    $powrot_tab = $_POST['powrot_tab'] ?? $tab;
    $extra_qs = '';

    try {
        switch ($akcja) {
            // --- REZERWACJE ---
            case 'dodaj_rezerwacje':
                $id_prac = ($_POST['id_pracownika'] ?? '') !== '' ? (int)$_POST['id_pracownika'] : null;
                $stmt = $pdo->prepare("CALL dodaj_rezerwacje(?, ?, ?, ?, ?, ?, ?)");
                $stmt->execute([
                    (int)$_POST['id_goscia'],
                    (int)$_POST['id_pokoju'],
                    $_POST['data_od'],
                    $_POST['data_do'],
                    (int)$_POST['liczba_osob'],
                    $id_prac,
                    trim($_POST['uwagi'] ?? '')
                ]);
                $_SESSION['ok'] = 'Utworzono nową rezerwację.';
                break;

            case 'zmien_status_rezerwacji':
                $id_prac = ($_POST['id_pracownika'] ?? '') !== '' ? (int)$_POST['id_pracownika'] : null;
                $stmt = $pdo->prepare("CALL edytuj_status_rezerwacji(?, ?, ?, ?)");
                $stmt->execute([
                    (int)$_POST['id_rezerwacji'],
                    $_POST['nowy_status'],
                    $id_prac,
                    trim($_POST['powod'] ?? '')
                ]);
                $_SESSION['ok'] = 'Zaktualizowano status rezerwacji (zapisano wpis w historii zmian).';
                break;

            case 'usun_rezerwacje':
                $stmt = $pdo->prepare("CALL usun_rezerwacje(?)");
                $stmt->execute([(int)$_POST['id_rezerwacji']]);
                $_SESSION['ok'] = 'Usunięto rezerwację.';
                break;

            // --- POKOJE ---
            case 'dodaj_pokoj':
                $balkon = isset($_POST['czy_balkon']) ? 'true' : 'false';
                $stmt = $pdo->prepare("CALL dodaj_pokoj(?, ?, ?, ?, CAST(? AS BOOLEAN))");
                $stmt->execute([
                    trim($_POST['numer_pokoju']),
                    (int)$_POST['pietro'],
                    (int)$_POST['id_typu'],
                    $_POST['status'],
                    $balkon
                ]);
                $_SESSION['ok'] = 'Dodano nowy pokój.';
                break;

            case 'edytuj_pokoj':
                $balkon = ($_POST['czy_balkon'] ?? '0') === '1' ? 'true' : 'false';
                $stmt = $pdo->prepare("CALL edytuj_pokoj(?, ?, ?, ?, ?, CAST(? AS BOOLEAN))");
                $stmt->execute([
                    (int)$_POST['id_pokoju'],
                    trim($_POST['numer_pokoju']),
                    (int)$_POST['pietro'],
                    (int)$_POST['id_typu'],
                    $_POST['status'],
                    $balkon
                ]);
                $_SESSION['ok'] = 'Zaktualizowano status pokoju.';
                break;

            case 'usun_pokoj':
                $stmt = $pdo->prepare("CALL usun_pokoj(?)");
                $stmt->execute([(int)$_POST['id_pokoju']]);
                $_SESSION['ok'] = 'Usunięto pokój.';
                break;

            // --- GOSCIE ---
            case 'dodaj_goscia':
                $stmt = $pdo->prepare("CALL dodaj_goscia(?, ?, ?, ?, ?, ?)");
                $stmt->execute([
                    trim($_POST['imie']),
                    trim($_POST['nazwisko']),
                    trim($_POST['email']),
                    trim($_POST['telefon']),
                    trim($_POST['nr_dokumentu'] ?? ''),
                    number_format((float)($_POST['rabat'] ?? 0), 2, '.', '')
                ]);
                $_SESSION['ok'] = 'Dodano nowego gościa.';
                break;

            case 'edytuj_goscia':
                $stmt = $pdo->prepare("CALL edytuj_goscia(?, ?, ?, ?, ?, ?, ?)");
                $stmt->execute([
                    (int)$_POST['id_goscia'],
                    trim($_POST['imie']),
                    trim($_POST['nazwisko']),
                    trim($_POST['email']),
                    trim($_POST['telefon']),
                    trim($_POST['nr_dokumentu'] ?? ''),
                    number_format((float)($_POST['rabat'] ?? 0), 2, '.', '')
                ]);
                $_SESSION['ok'] = 'Zapisano zmiany w danych gościa.';
                break;

            case 'usun_goscia':
                $stmt = $pdo->prepare("CALL usun_goscia(?)");
                $stmt->execute([(int)$_POST['id_goscia']]);
                $_SESSION['ok'] = 'Usunięto gościa z bazy.';
                break;

            // --- USLUGI I PLATNOSCI ---
            case 'dodaj_usluge_rez':
                $id_rez = (int)$_POST['id_rezerwacji'];
                $stmt = $pdo->prepare("CALL dodaj_usluge_do_rezerwacji(?, ?, ?, ?)");
                $stmt->execute([
                    $id_rez,
                    (int)$_POST['id_uslugi'],
                    (int)$_POST['ilosc'],
                    $_POST['data_realizacji'] ?: date('Y-m-d')
                ]);
                $_SESSION['ok'] = 'Dopisano usługę dodatkową do rezerwacji.';
                $extra_qs = '&rez_id=' . $id_rez;
                break;

            case 'usun_usluge_rez':
                $stmt = $pdo->prepare("CALL usun_usluge_z_rezerwacji(?)");
                $stmt->execute([(int)$_POST['id_rez_uslugi']]);
                $_SESSION['ok'] = 'Usunięto usługę z rachunku rezerwacji.';
                if (!empty($_POST['rez_id'])) {
                    $extra_qs = '&rez_id=' . (int)$_POST['rez_id'];
                }
                break;

            case 'dodaj_platnosc':
                $zaliczka = isset($_POST['czy_zaliczka']) ? 'true' : 'false';
                $stmt = $pdo->prepare("CALL dodaj_platnosc(?, ?, ?, ?, CAST(? AS BOOLEAN), ?)");
                $stmt->execute([
                    (int)$_POST['id_rezerwacji'],
                    number_format((float)$_POST['kwota'], 2, '.', ''),
                    $_POST['metoda'],
                    $_POST['status'],
                    $zaliczka,
                    trim($_POST['nr_transakcji'] ?? '')
                ]);
                $_SESSION['ok'] = 'Zarejestrowano płatność.';
                break;

            case 'edytuj_status_platnosci':
                $stmt = $pdo->prepare("CALL edytuj_status_platnosci(?, ?)");
                $stmt->execute([(int)$_POST['id_platnosci'], $_POST['nowy_status']]);
                $_SESSION['ok'] = 'Zmieniono status płatności.';
                break;

            case 'usun_platnosc':
                $stmt = $pdo->prepare("CALL usun_platnosc(?)");
                $stmt->execute([(int)$_POST['id_platnosci']]);
                $_SESSION['ok'] = 'Usunięto płatność.';
                break;
        }
    } catch (PDOException $ex) {
        $_SESSION['err'] = wyczysc_blad_pg($ex->getMessage());
    }

    header("Location: index.php?tab=" . urlencode($powrot_tab) . $extra_qs);
    exit;
}

// ============================================================================
// ODCZYT DANYCH (WYLACZNIE PRZEZ FUNKCJE BAZODANOWE SELECT * FROM ...)
// ============================================================================
$ok  = $_SESSION['ok']  ?? null;
$err = $_SESSION['err'] ?? null;
unset($_SESSION['ok'], $_SESSION['err']);

$rezerwacje = $pdo->query("SELECT * FROM pobierz_rezerwacje()")->fetchAll();
$pokoje     = $pdo->query("SELECT * FROM pobierz_pokoje()")->fetchAll();
$goscie     = $pdo->query("SELECT * FROM pobierz_gosci()")->fetchAll();
$pracownicy = $pdo->query("SELECT * FROM pobierz_pracownikow()")->fetchAll();
$typy_pokoi = $pdo->query("SELECT * FROM pobierz_typy_pokoi()")->fetchAll();
$uslugi     = $pdo->query("SELECT * FROM pobierz_uslugi()")->fetchAll();
$platnosci  = $pdo->query("SELECT * FROM pobierz_platnosci()")->fetchAll();
$historia   = $pdo->query("SELECT * FROM pobierz_historie_rezerwacji()")->fetchAll();

// Wyszukiwarka wolnych pokoi (jesli uzytkownik podal daty)
$szukaj_od = $_GET['szukaj_od'] ?? '';
$szukaj_do = $_GET['szukaj_do'] ?? '';
$wolne_pokoje = null;
if ($szukaj_od !== '' && $szukaj_do !== '') {
    try {
        $stmt = $pdo->prepare("SELECT * FROM pobierz_wolne_pokoje(?, ?)");
        $stmt->execute([$szukaj_od, $szukaj_do]);
        $wolne_pokoje = $stmt->fetchAll();
    } catch (PDOException $ex) {
        $err = wyczysc_blad_pg($ex->getMessage());
    }
}

// Edycja wybranego goscia
$edycja_goscia = null;
if ($tab === 'goscie' && !empty($_GET['edit_gosc'])) {
    foreach ($goscie as $g) {
        if ((int)$g['id_goscia'] === (int)$_GET['edit_gosc']) {
            $edycja_goscia = $g;
            break;
        }
    }
}

// Uslugi wybranej rezerwacji
$wybrana_rez_id = (int)($_GET['rez_id'] ?? ($rezerwacje[0]['id_rezerwacji'] ?? 0));
$uslugi_rezerwacji = [];
if ($tab === 'uslugi' && $wybrana_rez_id > 0) {
    $stmt = $pdo->prepare("SELECT * FROM pobierz_uslugi_rezerwacji(?)");
    $stmt->execute([$wybrana_rez_id]);
    $uslugi_rezerwacji = $stmt->fetchAll();
}

// Kolory etykiet statusow
function badge_status(string $s): string {
    $map = [
        'oczekujaca'   => 'warning text-dark',
        'potwierdzona' => 'primary',
        'zameldowana'  => 'success',
        'wymeldowana'  => 'secondary',
        'anulowana'    => 'danger',
        'dostepny'     => 'success',
        'zajety'       => 'danger',
        'sprzatanie'   => 'warning text-dark',
        'awaria'       => 'dark',
        'oplacona'     => 'success',
        'zwrocona'     => 'info text-dark',
        'nieudana'     => 'danger',
    ];
    $cls = $map[$s] ?? 'secondary';
    return '<span class="badge bg-' . $cls . '">' . e($s) . '</span>';
}
?>
<!doctype html>
<html lang="pl">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Hotel Grand — Panel Recepcjonisty (PostgreSQL + PHP)</title>
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/css/bootstrap.min.css" rel="stylesheet">
    <style>
        body { background-color: #f4f6f9; }
        .navbar { background-color: #1b365d; }
        .card { border: none; box-shadow: 0 1px 4px rgba(0,0,0,.08); }
        .table th { font-size: .85rem; text-transform: uppercase; color: #555; }
    </style>
</head>
<body>

<nav class="navbar navbar-dark mb-4">
    <div class="container-fluid px-4">
        <span class="navbar-brand fw-bold">🏨 System Rezerwacji Hotelowych — Panel Recepcjonisty</span>
        <span class="text-light small">PostgreSQL (PL/pgSQL CRUD) + PHP PDO</span>
    </div>
</nav>

<div class="container-fluid px-4 pb-5">

    <!-- Komunikaty z bazy danych -->
    <?php if ($ok): ?>
        <div class="alert alert-success alert-dismissible fade show">
            <strong>Sukces:</strong> <?= e($ok) ?>
            <button type="button" class="btn-close" data-bs-dismiss="alert"></button>
        </div>
    <?php endif; ?>
    <?php if ($err): ?>
        <div class="alert alert-danger alert-dismissible fade show">
            <strong>Błąd z bazy PostgreSQL:</strong> <?= e($err) ?>
            <button type="button" class="btn-close" data-bs-dismiss="alert"></button>
        </div>
    <?php endif; ?>

    <!-- Nawigacja zakladek -->
    <ul class="nav nav-pills mb-4 bg-white p-2 rounded shadow-sm">
        <li class="nav-item">
            <a class="nav-link <?= $tab === 'rezerwacje' ? 'active' : '' ?>" href="?tab=rezerwacje">
                📅 Rezerwacje (<?= count($rezerwacje) ?>)
            </a>
        </li>
        <li class="nav-item">
            <a class="nav-link <?= $tab === 'pokoje' ? 'active' : '' ?>" href="?tab=pokoje">
                🛏️ Pokoje (<?= count($pokoje) ?>)
            </a>
        </li>
        <li class="nav-item">
            <a class="nav-link <?= $tab === 'goscie' ? 'active' : '' ?>" href="?tab=goscie">
                👤 Goście (<?= count($goscie) ?>)
            </a>
        </li>
        <li class="nav-item">
            <a class="nav-link <?= $tab === 'uslugi' ? 'active' : '' ?>" href="?tab=uslugi">
                💳 Usługi i Płatności
            </a>
        </li>
        <li class="nav-item">
            <a class="nav-link <?= $tab === 'historia' ? 'active' : '' ?>" href="?tab=historia">
                📜 Historia zmian (<?= count($historia) ?>)
            </a>
        </li>
    </ul>

    <!-- ================================================================== -->
    <!-- ZAKLADKA 1: REZERWACJE                                             -->
    <!-- ================================================================== -->
    <?php if ($tab === 'rezerwacje'): ?>
        <div class="row g-4 mb-4">
            <!-- Formularz: Nowa rezerwacja -->
            <div class="col-lg-7">
                <div class="card h-100">
                    <div class="card-header bg-white fw-bold">➕ Nowa rezerwacja (CALL dodaj_rezerwacje)</div>
                    <div class="card-body">
                        <form method="post" class="row g-2">
                            <input type="hidden" name="akcja" value="dodaj_rezerwacje">
                            <input type="hidden" name="powrot_tab" value="rezerwacje">

                            <div class="col-md-6">
                                <label class="form-label small mb-1">Gość</label>
                                <select name="id_goscia" class="form-select form-select-sm" required>
                                    <?php foreach ($goscie as $g): ?>
                                        <option value="<?= (int)$g['id_goscia'] ?>">
                                            <?= e($g['imie'] . ' ' . $g['nazwisko']) ?> (rabat <?= e($g['rabat_staly_procent']) ?>%)
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-6">
                                <label class="form-label small mb-1">Pokój</label>
                                <select name="id_pokoju" class="form-select form-select-sm" required>
                                    <?php foreach ($pokoje as $p): ?>
                                        <option value="<?= (int)$p['id_pokoju'] ?>">
                                            Pokój <?= e($p['numer_pokoju']) ?> — <?= e($p['typ_pokoju']) ?> (max <?= (int)$p['max_osob'] ?> os., <?= e($p['status']) ?>)
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small mb-1">Zameldowanie</label>
                                <input type="date" name="data_od" class="form-control form-control-sm" value="<?= date('Y-m-d', strtotime('+1 day')) ?>" required>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small mb-1">Wymeldowanie</label>
                                <input type="date" name="data_do" class="form-control form-control-sm" value="<?= date('Y-m-d', strtotime('+3 days')) ?>" required>
                            </div>
                            <div class="col-md-2">
                                <label class="form-label small mb-1">Liczba osób</label>
                                <input type="number" name="liczba_osob" min="1" max="6" value="1" class="form-control form-control-sm" required>
                            </div>
                            <div class="col-md-4">
                                <label class="form-label small mb-1">Obsługujący pracownik</label>
                                <select name="id_pracownika" class="form-select form-select-sm">
                                    <option value="">-- Rezerwacja Online --</option>
                                    <?php foreach ($pracownicy as $pr): ?>
                                        <option value="<?= (int)$pr['id_pracownika'] ?>">
                                            <?= e($pr['imie'] . ' ' . $pr['nazwisko']) ?> (<?= e($pr['rola']) ?>)
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-9">
                                <input type="text" name="uwagi" class="form-control form-control-sm" placeholder="Uwagi do rezerwacji (opcjonalnie)">
                            </div>
                            <div class="col-md-3 d-grid">
                                <button type="submit" class="btn btn-primary btn-sm">Utwórz rezerwację</button>
                            </div>
                        </form>
                    </div>
                </div>
            </div>

            <!-- Wyszukiwarka wolnych pokoi -->
            <div class="col-lg-5">
                <div class="card h-100">
                    <div class="card-header bg-white fw-bold">🔍 Sprawdź wolne pokoje (pobierz_wolne_pokoje)</div>
                    <div class="card-body">
                        <form method="get" class="row g-2 mb-3">
                            <input type="hidden" name="tab" value="rezerwacje">
                            <div class="col-md-5">
                                <input type="date" name="szukaj_od" class="form-control form-control-sm" value="<?= e($szukaj_od ?: date('Y-m-d', strtotime('+1 day'))) ?>" required>
                            </div>
                            <div class="col-md-5">
                                <input type="date" name="szukaj_do" class="form-control form-control-sm" value="<?= e($szukaj_do ?: date('Y-m-d', strtotime('+4 days'))) ?>" required>
                            </div>
                            <div class="col-md-2 d-grid">
                                <button type="submit" class="btn btn-outline-primary btn-sm">Szukaj</button>
                            </div>
                        </form>

                        <?php if ($wolne_pokoje !== null): ?>
                            <div class="small text-muted mb-1">Dostępne pokoje (<?= count($wolne_pokoje) ?>) z ceną sezonową za dobę:</div>
                            <div style="max-height: 150px; overflow-y: auto;">
                                <table class="table table-sm table-bordered mb-0 small">
                                    <thead><tr><th>Nr</th><th>Standard</th><th>Os.</th><th>Cena/doba</th></tr></thead>
                                    <tbody>
                                        <?php foreach ($wolne_pokoje as $wp): ?>
                                            <tr>
                                                <td><strong><?= e($wp['numer_pokoju']) ?></strong></td>
                                                <td><?= e($wp['typ_pokoju']) ?></td>
                                                <td><?= (int)$wp['max_osob'] ?></td>
                                                <td><?= number_format((float)$wp['cena_za_dobe'], 2, ',', ' ') ?> zł</td>
                                            </tr>
                                        <?php endforeach; ?>
                                    </tbody>
                                </table>
                            </div>
                        <?php else: ?>
                            <p class="text-muted small mb-0">Wybierz zakres dat i kliknij <strong>Szukaj</strong>, aby wywołać funkcję <code>pobierz_wolne_pokoje()</code> i sprawdzić stawki sezonowe.</p>
                        <?php endif; ?>
                    </div>
                </div>
            </div>
        </div>

        <!-- Tabela rezerwacji -->
        <div class="card">
            <div class="card-header bg-white fw-bold">Lista rezerwacji (pobierz_rezerwacje)</div>
            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0 small">
                    <thead class="table-light">
                        <tr>
                            <th>Kod</th>
                            <th>Gość</th>
                            <th>Pokoje</th>
                            <th>Termin pobytu</th>
                            <th>Status</th>
                            <th>Koszt</th>
                            <th>Wpłacono</th>
                            <th>Zmiana statusu / Akcje</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($rezerwacje as $r): ?>
                            <?php $saldo = (float)$r['koszt_calkowity'] - (float)$r['wplacono']; ?>
                            <tr>
                                <td><strong><?= e($r['kod_rezerwacji']) ?></strong><br><span class="text-muted">ID: <?= (int)$r['id_rezerwacji'] ?></span></td>
                                <td><?= e($r['gosc']) ?><?php if ((float)$r['rabat_procent'] > 0): ?><br><span class="text-success">Rabat <?= e($r['rabat_procent']) ?>%</span><?php endif; ?></td>
                                <td><span class="badge bg-light text-dark border"><?= e($r['pokoje_lista']) ?></span></td>
                                <td><?= e($r['data_zameldowania_plan']) ?> → <?= e($r['data_wymeldowania_plan']) ?></td>
                                <td><?= badge_status($r['status']) ?></td>
                                <td><strong><?= number_format((float)$r['koszt_calkowity'], 2, ',', ' ') ?> zł</strong></td>
                                <td>
                                    <?= number_format((float)$r['wplacono'], 2, ',', ' ') ?> zł
                                    <?php if ($saldo > 0 && $r['status'] !== 'anulowana'): ?>
                                        <br><span class="text-danger">Do dopłaty: <?= number_format($saldo, 2, ',', ' ') ?> zł</span>
                                    <?php endif; ?>
                                </td>
                                <td>
                                    <div class="d-flex gap-1 align-items-center">
                                        <form method="post" class="d-flex gap-1">
                                            <input type="hidden" name="akcja" value="zmien_status_rezerwacji">
                                            <input type="hidden" name="powrot_tab" value="rezerwacje">
                                            <input type="hidden" name="id_rezerwacji" value="<?= (int)$r['id_rezerwacji'] ?>">
                                            <input type="hidden" name="id_pracownika" value="1">
                                            <select name="nowy_status" class="form-select form-select-sm" style="width: 135px;">
                                                <?php foreach (['oczekujaca', 'potwierdzona', 'zameldowana', 'wymeldowana', 'anulowana'] as $st): ?>
                                                    <option value="<?= $st ?>" <?= $r['status'] === $st ? 'selected' : '' ?>><?= $st ?></option>
                                                <?php endforeach; ?>
                                            </select>
                                            <button type="submit" class="btn btn-outline-primary btn-sm">Zapisz</button>
                                        </form>
                                        <form method="post" onsubmit="return confirm('Usunąć rezerwację <?= e($r['kod_rezerwacji']) ?>?');">
                                            <input type="hidden" name="akcja" value="usun_rezerwacje">
                                            <input type="hidden" name="powrot_tab" value="rezerwacje">
                                            <input type="hidden" name="id_rezerwacji" value="<?= (int)$r['id_rezerwacji'] ?>">
                                            <button type="submit" class="btn btn-outline-danger btn-sm">Usuń</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        </div>

    <!-- ================================================================== -->
    <!-- ZAKLADKA 2: POKOJE                                                 -->
    <!-- ================================================================== -->
    <?php elseif ($tab === 'pokoje'): ?>
        <div class="card mb-4">
            <div class="card-header bg-white fw-bold">➕ Dodaj nowy pokój (CALL dodaj_pokoj)</div>
            <div class="card-body">
                <form method="post" class="row g-2 align-items-end">
                    <input type="hidden" name="akcja" value="dodaj_pokoj">
                    <input type="hidden" name="powrot_tab" value="pokoje">
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Numer pokoju</label>
                        <input type="text" name="numer_pokoju" class="form-control form-control-sm" placeholder="np. 401" required>
                    </div>
                    <div class="col-md-1">
                        <label class="form-label small mb-1">Piętro</label>
                        <input type="number" name="pietro" min="0" value="1" class="form-control form-control-sm" required>
                    </div>
                    <div class="col-md-3">
                        <label class="form-label small mb-1">Standard</label>
                        <select name="id_typu" class="form-select form-select-sm" required>
                            <?php foreach ($typy_pokoi as $tp): ?>
                                <option value="<?= (int)$tp['id_typu'] ?>"><?= e($tp['nazwa']) ?> (<?= e($tp['cena_bazowa']) ?> zł)</option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Status</label>
                        <select name="status" class="form-select form-select-sm">
                            <option value="dostepny">dostepny</option>
                            <option value="sprzatanie">sprzatanie</option>
                            <option value="awaria">awaria</option>
                        </select>
                    </div>
                    <div class="col-md-2">
                        <div class="form-check mb-1">
                            <input class="form-check-input" type="checkbox" name="czy_balkon" id="balkonCheck">
                            <label class="form-check-label small" for="balkonCheck">Posiada balkon</label>
                        </div>
                    </div>
                    <div class="col-md-2 d-grid">
                        <button type="submit" class="btn btn-primary btn-sm">Dodaj pokój</button>
                    </div>
                </form>
            </div>
        </div>

        <div class="card">
            <div class="card-header bg-white fw-bold">Ewidencja pokoi (pobierz_pokoje)</div>
            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0 small">
                    <thead class="table-light">
                        <tr>
                            <th>Nr</th>
                            <th>Piętro</th>
                            <th>Standard</th>
                            <th>Max osób</th>
                            <th>Cena bazowa</th>
                            <th>Balkon</th>
                            <th>Status</th>
                            <th>Zmień status / Usuń</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($pokoje as $p): ?>
                            <tr>
                                <td><strong><?= e($p['numer_pokoju']) ?></strong></td>
                                <td><?= (int)$p['pietro'] ?></td>
                                <td><?= e($p['typ_pokoju']) ?></td>
                                <td><?= (int)$p['max_osob'] ?></td>
                                <td><?= number_format((float)$p['cena_bazowa'], 2, ',', ' ') ?> zł</td>
                                <td><?= $p['czy_balkon'] ? 'Tak' : 'Nie' ?></td>
                                <td><?= badge_status($p['status']) ?></td>
                                <td>
                                    <div class="d-flex gap-1">
                                        <form method="post" class="d-flex gap-1">
                                            <input type="hidden" name="akcja" value="edytuj_pokoj">
                                            <input type="hidden" name="powrot_tab" value="pokoje">
                                            <input type="hidden" name="id_pokoju" value="<?= (int)$p['id_pokoju'] ?>">
                                            <input type="hidden" name="numer_pokoju" value="<?= e($p['numer_pokoju']) ?>">
                                            <input type="hidden" name="pietro" value="<?= (int)$p['pietro'] ?>">
                                            <input type="hidden" name="id_typu" value="<?= (int)$p['id_typu'] ?>">
                                            <input type="hidden" name="czy_balkon" value="<?= $p['czy_balkon'] ? '1' : '0' ?>">
                                            <select name="status" class="form-select form-select-sm" style="width: 125px;">
                                                <?php foreach (['dostepny', 'zajety', 'sprzatanie', 'awaria'] as $st): ?>
                                                    <option value="<?= $st ?>" <?= $p['status'] === $st ? 'selected' : '' ?>><?= $st ?></option>
                                                <?php endforeach; ?>
                                            </select>
                                            <button type="submit" class="btn btn-outline-primary btn-sm">Zapisz</button>
                                        </form>
                                        <form method="post" onsubmit="return confirm('Usunąć pokój <?= e($p['numer_pokoju']) ?>?');">
                                            <input type="hidden" name="akcja" value="usun_pokoj">
                                            <input type="hidden" name="powrot_tab" value="pokoje">
                                            <input type="hidden" name="id_pokoju" value="<?= (int)$p['id_pokoju'] ?>">
                                            <button type="submit" class="btn btn-outline-danger btn-sm">Usuń</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        </div>

    <!-- ================================================================== -->
    <!-- ZAKLADKA 3: GOSCIE                                                 -->
    <!-- ================================================================== -->
    <?php elseif ($tab === 'goscie'): ?>
        <div class="card mb-4">
            <div class="card-header bg-white fw-bold">
                <?= $edycja_goscia ? '✏️ Edycja gościa ID #' . (int)$edycja_goscia['id_goscia'] . ' (CALL edytuj_goscia)' : '➕ Dodaj nowego gościa (CALL dodaj_goscia)' ?>
            </div>
            <div class="card-body">
                <form method="post" class="row g-2 align-items-end">
                    <input type="hidden" name="akcja" value="<?= $edycja_goscia ? 'edytuj_goscia' : 'dodaj_goscia' ?>">
                    <input type="hidden" name="powrot_tab" value="goscie">
                    <?php if ($edycja_goscia): ?>
                        <input type="hidden" name="id_goscia" value="<?= (int)$edycja_goscia['id_goscia'] ?>">
                    <?php endif; ?>

                    <div class="col-md-2">
                        <label class="form-label small mb-1">Imię</label>
                        <input type="text" name="imie" class="form-control form-control-sm" value="<?= e($edycja_goscia['imie'] ?? '') ?>" required>
                    </div>
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Nazwisko</label>
                        <input type="text" name="nazwisko" class="form-control form-control-sm" value="<?= e($edycja_goscia['nazwisko'] ?? '') ?>" required>
                    </div>
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Email</label>
                        <input type="email" name="email" class="form-control form-control-sm" value="<?= e($edycja_goscia['email'] ?? '') ?>" required>
                    </div>
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Telefon</label>
                        <input type="text" name="telefon" class="form-control form-control-sm" value="<?= e($edycja_goscia['telefon'] ?? '') ?>" required>
                    </div>
                    <div class="col-md-2">
                        <label class="form-label small mb-1">Nr dokumentu</label>
                        <input type="text" name="nr_dokumentu" class="form-control form-control-sm" value="<?= e($edycja_goscia['nr_dokumentu'] ?? '') ?>">
                    </div>
                    <div class="col-md-1">
                        <label class="form-label small mb-1">Rabat %</label>
                        <input type="number" step="0.5" min="0" max="50" name="rabat" class="form-control form-control-sm" value="<?= e($edycja_goscia['rabat_staly_procent'] ?? '0') ?>">
                    </div>
                    <div class="col-md-1 d-grid gap-1">
                        <button type="submit" class="btn btn-primary btn-sm"><?= $edycja_goscia ? 'Zapisz' : 'Dodaj' ?></button>
                        <?php if ($edycja_goscia): ?>
                            <a href="?tab=goscie" class="btn btn-outline-secondary btn-sm">Anuluj</a>
                        <?php endif; ?>
                    </div>
                </form>
            </div>
        </div>

        <div class="card">
            <div class="card-header bg-white fw-bold">Lista gości (pobierz_gosci)</div>
            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0 small">
                    <thead class="table-light">
                        <tr>
                            <th>ID</th>
                            <th>Imię i nazwisko</th>
                            <th>Email</th>
                            <th>Telefon</th>
                            <th>Nr dokumentu</th>
                            <th>Stały rabat</th>
                            <th>Akcje</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($goscie as $g): ?>
                            <tr>
                                <td><?= (int)$g['id_goscia'] ?></td>
                                <td><strong><?= e($g['imie'] . ' ' . $g['nazwisko']) ?></strong></td>
                                <td><?= e($g['email']) ?></td>
                                <td><?= e($g['telefon']) ?></td>
                                <td><?= e($g['nr_dokumentu'] ?: '-') ?></td>
                                <td><?= e($g['rabat_staly_procent']) ?>%</td>
                                <td>
                                    <div class="d-flex gap-1">
                                        <a href="?tab=goscie&edit_gosc=<?= (int)$g['id_goscia'] ?>" class="btn btn-outline-primary btn-sm">Edytuj</a>
                                        <form method="post" onsubmit="return confirm('Usunąć gościa <?= e($g['imie'] . ' ' . $g['nazwisko']) ?>?');">
                                            <input type="hidden" name="akcja" value="usun_goscia">
                                            <input type="hidden" name="powrot_tab" value="goscie">
                                            <input type="hidden" name="id_goscia" value="<?= (int)$g['id_goscia'] ?>">
                                            <button type="submit" class="btn btn-outline-danger btn-sm">Usuń</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        </div>

    <!-- ================================================================== -->
    <!-- ZAKLADKA 4: USLUGI I PLATNOSCI                                     -->
    <!-- ================================================================== -->
    <?php elseif ($tab === 'uslugi'): ?>
        <div class="row g-4">
            <!-- Lewa kolumna: Uslugi dodatkowe -->
            <div class="col-lg-6">
                <div class="card mb-4">
                    <div class="card-header bg-white fw-bold">🍽️ Dopisz usługę do rezerwacji (CALL dodaj_usluge_do_rezerwacji)</div>
                    <div class="card-body">
                        <form method="post" class="row g-2">
                            <input type="hidden" name="akcja" value="dodaj_usluge_rez">
                            <input type="hidden" name="powrot_tab" value="uslugi">
                            <div class="col-md-6">
                                <label class="form-label small mb-1">Rezerwacja</label>
                                <select name="id_rezerwacji" class="form-select form-select-sm" required>
                                    <?php foreach ($rezerwacje as $r): ?>
                                        <option value="<?= (int)$r['id_rezerwacji'] ?>" <?= (int)$r['id_rezerwacji'] === $wybrana_rez_id ? 'selected' : '' ?>>
                                            <?= e($r['kod_rezerwacji']) ?> — <?= e($r['gosc']) ?>
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-6">
                                <label class="form-label small mb-1">Usługa</label>
                                <select name="id_uslugi" class="form-select form-select-sm" required>
                                    <?php foreach ($uslugi as $u): ?>
                                        <option value="<?= (int)$u['id_uslugi'] ?>">
                                            <?= e($u['nazwa']) ?> (<?= e($u['cena']) ?> zł / <?= e($u['jednostka']) ?>)
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small mb-1">Ilość</label>
                                <input type="number" name="ilosc" min="1" value="1" class="form-control form-control-sm" required>
                            </div>
                            <div class="col-md-5">
                                <label class="form-label small mb-1">Data realizacji</label>
                                <input type="date" name="data_realizacji" value="<?= date('Y-m-d') ?>" class="form-control form-control-sm">
                            </div>
                            <div class="col-md-4 d-grid align-items-end">
                                <label class="form-label small mb-1">&nbsp;</label>
                                <button type="submit" class="btn btn-primary btn-sm">Dolicz do rachunku</button>
                            </div>
                        </form>
                    </div>
                </div>

                <div class="card">
                    <div class="card-header bg-white d-flex justify-content-between align-items-center">
                        <span class="fw-bold">Usługi w rezerwacji (pobierz_uslugi_rezerwacji)</span>
                        <form method="get" class="d-flex gap-1">
                            <input type="hidden" name="tab" value="uslugi">
                            <select name="rez_id" class="form-select form-select-sm" onchange="this.form.submit()">
                                <?php foreach ($rezerwacje as $r): ?>
                                    <option value="<?= (int)$r['id_rezerwacji'] ?>" <?= (int)$r['id_rezerwacji'] === $wybrana_rez_id ? 'selected' : '' ?>>
                                        <?= e($r['kod_rezerwacji']) ?> (<?= e($r['gosc']) ?>)
                                    </option>
                                <?php endforeach; ?>
                            </select>
                        </form>
                    </div>
                    <div class="table-responsive">
                        <table class="table table-sm align-middle mb-0 small">
                            <thead class="table-light">
                                <tr><th>Usługa</th><th>Ilość</th><th>Cena jedn.</th><th>Wartość</th><th>Data</th><th></th></tr>
                            </thead>
                            <tbody>
                                <?php if (empty($uslugi_rezerwacji)): ?>
                                    <tr><td colspan="6" class="text-center text-muted py-3">Brak zamówionych usług dla tej rezerwacji.</td></tr>
                                <?php else: ?>
                                    <?php foreach ($uslugi_rezerwacji as $ur): ?>
                                        <tr>
                                            <td><?= e($ur['nazwa_uslugi']) ?></td>
                                            <td><?= (int)$ur['ilosc'] ?></td>
                                            <td><?= number_format((float)$ur['cena_jednostkowa'], 2, ',', ' ') ?> zł</td>
                                            <td><strong><?= number_format((float)$ur['wartosc'], 2, ',', ' ') ?> zł</strong></td>
                                            <td><?= e($ur['data_realizacji']) ?></td>
                                            <td>
                                                <form method="post">
                                                    <input type="hidden" name="akcja" value="usun_usluge_rez">
                                                    <input type="hidden" name="powrot_tab" value="uslugi">
                                                    <input type="hidden" name="rez_id" value="<?= $wybrana_rez_id ?>">
                                                    <input type="hidden" name="id_rez_uslugi" value="<?= (int)$ur['id_rez_uslugi'] ?>">
                                                    <button type="submit" class="btn btn-outline-danger btn-sm py-0">×</button>
                                                </form>
                                            </td>
                                        </tr>
                                    <?php endforeach; ?>
                                <?php endif; ?>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Prawa kolumna: Platnosci -->
            <div class="col-lg-6">
                <div class="card mb-4">
                    <div class="card-header bg-white fw-bold">💳 Zarejestruj płatność (CALL dodaj_platnosc)</div>
                    <div class="card-body">
                        <form method="post" class="row g-2">
                            <input type="hidden" name="akcja" value="dodaj_platnosc">
                            <input type="hidden" name="powrot_tab" value="uslugi">
                            <div class="col-md-6">
                                <label class="form-label small mb-1">Rezerwacja</label>
                                <select name="id_rezerwacji" class="form-select form-select-sm" required>
                                    <?php foreach ($rezerwacje as $r): ?>
                                        <option value="<?= (int)$r['id_rezerwacji'] ?>">
                                            <?= e($r['kod_rezerwacji']) ?> — <?= e($r['gosc']) ?>
                                        </option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small mb-1">Kwota (zł)</label>
                                <input type="number" step="0.01" min="1" name="kwota" class="form-control form-control-sm" required>
                            </div>
                            <div class="col-md-3">
                                <label class="form-label small mb-1">Metoda</label>
                                <select name="metoda" class="form-select form-select-sm">
                                    <option value="karta">karta</option>
                                    <option value="gotowka">gotowka</option>
                                    <option value="przelew">przelew</option>
                                    <option value="blik">blik</option>
                                </select>
                            </div>
                            <div class="col-md-4">
                                <label class="form-label small mb-1">Status</label>
                                <select name="status" class="form-select form-select-sm">
                                    <option value="oplacona">oplacona</option>
                                    <option value="oczekujaca">oczekujaca</option>
                                    <option value="zwrocona">zwrocona</option>
                                </select>
                            </div>
                            <div class="col-md-4 d-flex align-items-end">
                                <div class="form-check mb-1">
                                    <input class="form-check-input" type="checkbox" name="czy_zaliczka" id="zaliczkaCheck">
                                    <label class="form-check-label small" for="zaliczkaCheck">Zaliczka</label>
                                </div>
                            </div>
                            <div class="col-md-4 d-grid align-items-end">
                                <button type="submit" class="btn btn-success btn-sm">Zapisz wpłatę</button>
                            </div>
                        </form>
                    </div>
                </div>

                <div class="card">
                    <div class="card-header bg-white fw-bold">Rejestr płatności (pobierz_platnosci)</div>
                    <div class="table-responsive" style="max-height: 360px; overflow-y: auto;">
                        <table class="table table-sm table-hover align-middle mb-0 small">
                            <thead class="table-light">
                                <tr><th>Rezerwacja</th><th>Kwota</th><th>Metoda</th><th>Status</th><th>Akcje</th></tr>
                            </thead>
                            <tbody>
                                <?php foreach ($platnosci as $pl): ?>
                                    <tr>
                                        <td>
                                            <strong><?= e($pl['kod_rezerwacji']) ?></strong>
                                            <?= $pl['czy_zaliczka'] ? '<span class="badge bg-info text-dark">zaliczka</span>' : '' ?>
                                            <br><span class="text-muted"><?= e($pl['nr_transakcji']) ?></span>
                                        </td>
                                        <td><strong><?= number_format((float)$pl['kwota'], 2, ',', ' ') ?> zł</strong></td>
                                        <td><?= e($pl['metoda']) ?></td>
                                        <td><?= badge_status($pl['status']) ?></td>
                                        <td>
                                            <div class="d-flex gap-1">
                                                <form method="post" class="d-flex gap-1">
                                                    <input type="hidden" name="akcja" value="edytuj_status_platnosci">
                                                    <input type="hidden" name="powrot_tab" value="uslugi">
                                                    <input type="hidden" name="id_platnosci" value="<?= (int)$pl['id_platnosci'] ?>">
                                                    <select name="nowy_status" class="form-select form-select-sm" style="width: 110px;">
                                                        <?php foreach (['oczekujaca', 'oplacona', 'zwrocona', 'nieudana'] as $st): ?>
                                                            <option value="<?= $st ?>" <?= $pl['status'] === $st ? 'selected' : '' ?>><?= $st ?></option>
                                                        <?php endforeach; ?>
                                                    </select>
                                                    <button type="submit" class="btn btn-outline-primary btn-sm">OK</button>
                                                </form>
                                                <form method="post" onsubmit="return confirm('Usunąć tę płatność?');">
                                                    <input type="hidden" name="akcja" value="usun_platnosc">
                                                    <input type="hidden" name="powrot_tab" value="uslugi">
                                                    <input type="hidden" name="id_platnosci" value="<?= (int)$pl['id_platnosci'] ?>">
                                                    <button type="submit" class="btn btn-outline-danger btn-sm">×</button>
                                                </form>
                                            </div>
                                        </td>
                                    </tr>
                                <?php endforeach; ?>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>
        </div>

    <!-- ================================================================== -->
    <!-- ZAKLADKA 5: HISTORIA ZMIAN (AUDYT)                                 -->
    <!-- ================================================================== -->
    <?php elseif ($tab === 'historia'): ?>
        <div class="card">
            <div class="card-header bg-white fw-bold">Audyt zmian statusów rezerwacji (pobierz_historie_rezerwacji)</div>
            <div class="table-responsive">
                <table class="table table-hover align-middle mb-0 small">
                    <thead class="table-light">
                        <tr>
                            <th>Data zmiany</th>
                            <th>Kod rezerwacji</th>
                            <th>Pracownik</th>
                            <th>Zmiana statusu</th>
                            <th>Powód</th>
                        </tr>
                    </thead>
                    <tbody>
                        <?php foreach ($historia as $h): ?>
                            <tr>
                                <td><?= e(substr($h['data_zmiany'], 0, 19)) ?></td>
                                <td><strong><?= e($h['kod_rezerwacji']) ?></strong></td>
                                <td><?= e($h['pracownik']) ?></td>
                                <td>
                                    <?= $h['stary_status'] ? badge_status($h['stary_status']) : '<span class="text-muted">nowa</span>' ?>
                                    →
                                    <?= badge_status($h['nowy_status']) ?>
                                </td>
                                <td><?= e($h['powod']) ?></td>
                            </tr>
                        <?php endforeach; ?>
                    </tbody>
                </table>
            </div>
        </div>
    <?php endif; ?>

</div>
<script src="https://cdn.jsdelivr.net/npm/bootstrap@5.3.3/dist/js/bootstrap.bundle.min.js"></script>
</body>
</html>