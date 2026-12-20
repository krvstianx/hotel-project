--
-- PostgreSQL database dump
--

\restrict WeDmrQEapado2qrKO2BTA3bFKlY9JgQh8qjB6dfMY0dajuuBlBe1DyZ6ftPGpRo

-- Dumped from database version 18.3
-- Dumped by pg_dump version 18.3

-- Started on 2026-12-20 19:46:28

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- TOC entry 920 (class 1247 OID 16992)
-- Name: metoda_platnosci_enum; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.metoda_platnosci_enum AS ENUM (
    'karta',
    'gotowka',
    'przelew',
    'blik'
);


ALTER TYPE public.metoda_platnosci_enum OWNER TO postgres;

--
-- TOC entry 926 (class 1247 OID 17012)
-- Name: rola_pracownika_enum; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.rola_pracownika_enum AS ENUM (
    'recepcjonista',
    'manager',
    'admin',
    'obsluga'
);


ALTER TYPE public.rola_pracownika_enum OWNER TO postgres;

--
-- TOC entry 923 (class 1247 OID 17002)
-- Name: status_platnosci_enum; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.status_platnosci_enum AS ENUM (
    'oczekujaca',
    'oplacona',
    'zwrocona',
    'nieudana'
);


ALTER TYPE public.status_platnosci_enum OWNER TO postgres;

--
-- TOC entry 914 (class 1247 OID 16970)
-- Name: status_pokoju_enum; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.status_pokoju_enum AS ENUM (
    'dostepny',
    'zajety',
    'sprzatanie',
    'awaria'
);


ALTER TYPE public.status_pokoju_enum OWNER TO postgres;

--
-- TOC entry 917 (class 1247 OID 16980)
-- Name: status_rezerwacji_enum; Type: TYPE; Schema: public; Owner: postgres
--

CREATE TYPE public.status_rezerwacji_enum AS ENUM (
    'oczekujaca',
    'potwierdzona',
    'zameldowana',
    'wymeldowana',
    'anulowana'
);


ALTER TYPE public.status_rezerwacji_enum OWNER TO postgres;

--
-- TOC entry 242 (class 1255 OID 17291)
-- Name: czy_pokoj_dostepny(integer, date, date); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.czy_pokoj_dostepny(p_id_pokoju integer, p_data_od date, p_data_do date) RETURNS boolean
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_status  status_pokoju_enum;
    v_kolizje INT;
BEGIN
    SELECT p.status INTO v_status
    FROM pokoje p
    WHERE p.id_pokoju = p_id_pokoju;

    IF v_status IS NULL OR v_status = 'awaria' THEN
        RETURN FALSE;
    END IF;

    SELECT COUNT(*) INTO v_kolizje
    FROM szczegoly_rezerwacji sr
    JOIN rezerwacje r ON r.id_rezerwacji = sr.id_rezerwacji
    WHERE sr.id_pokoju = p_id_pokoju
      AND r.status NOT IN ('anulowana', 'wymeldowana')
      AND r.data_zameldowania_plan < p_data_do
      AND r.data_wymeldowania_plan > p_data_od;

    RETURN (v_kolizje = 0);
END;
$$;


ALTER FUNCTION public.czy_pokoj_dostepny(p_id_pokoju integer, p_data_od date, p_data_do date) OWNER TO postgres;

--
-- TOC entry 267 (class 1255 OID 17302)
-- Name: dodaj_cennik(integer, character varying, date, date, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_cennik(IN p_id_typu integer, IN p_nazwa_sezonu character varying, IN p_data_od date, IN p_data_do date, IN p_mnoznik numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO cenniki_sezonowe (id_typu, nazwa_sezonu, data_od, data_do, mnoznik_ceny)
    VALUES (p_id_typu, p_nazwa_sezonu, p_data_od, p_data_do, p_mnoznik);
END;
$$;


ALTER PROCEDURE public.dodaj_cennik(IN p_id_typu integer, IN p_nazwa_sezonu character varying, IN p_data_od date, IN p_data_do date, IN p_mnoznik numeric) OWNER TO postgres;

--
-- TOC entry 249 (class 1255 OID 17294)
-- Name: dodaj_goscia(character varying, character varying, character varying, character varying, character varying, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_goscia(IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_telefon character varying, IN p_nr_dokumentu character varying DEFAULT NULL::character varying, IN p_rabat numeric DEFAULT 0.00)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO goscie (imie, nazwisko, email, telefon, nr_dokumentu, rabat_staly_procent)
    VALUES (p_imie, p_nazwisko, p_email, p_telefon, NULLIF(p_nr_dokumentu, ''), p_rabat);
END;
$$;


ALTER PROCEDURE public.dodaj_goscia(IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_telefon character varying, IN p_nr_dokumentu character varying, IN p_rabat numeric) OWNER TO postgres;

--
-- TOC entry 290 (class 1255 OID 17328)
-- Name: dodaj_platnosc(integer, numeric, character varying, character varying, boolean, character varying); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_platnosc(IN p_id_rezerwacji integer, IN p_kwota numeric, IN p_metoda character varying, IN p_status character varying DEFAULT 'oplacona'::character varying, IN p_czy_zaliczka boolean DEFAULT false, IN p_nr_transakcji character varying DEFAULT NULL::character varying)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_nowe_id INT;
    v_nr_trx  VARCHAR(100);
BEGIN
    v_nowe_id := nextval(pg_get_serial_sequence('platnosci', 'id_platnosci'));
    v_nr_trx := COALESCE(
        NULLIF(p_nr_transakcji, ''),
        'TRX-' || EXTRACT(YEAR FROM CURRENT_DATE)::INT || '-' || LPAD(v_nowe_id::TEXT, 4, '0')
    );

    INSERT INTO platnosci (id_platnosci, id_rezerwacji, kwota, metoda, status, czy_zaliczka, nr_transakcji)
    VALUES (
        v_nowe_id, p_id_rezerwacji, p_kwota,
        p_metoda::metoda_platnosci_enum,
        p_status::status_platnosci_enum,
        p_czy_zaliczka, v_nr_trx
    );
END;
$$;


ALTER PROCEDURE public.dodaj_platnosc(IN p_id_rezerwacji integer, IN p_kwota numeric, IN p_metoda character varying, IN p_status character varying, IN p_czy_zaliczka boolean, IN p_nr_transakcji character varying) OWNER TO postgres;

--
-- TOC entry 273 (class 1255 OID 17307)
-- Name: dodaj_pokoj(character varying, integer, integer, character varying, boolean); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_pokoj(IN p_numer_pokoju character varying, IN p_pietro integer, IN p_id_typu integer, IN p_status character varying DEFAULT 'dostepny'::character varying, IN p_czy_balkon boolean DEFAULT false)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO pokoje (numer_pokoju, pietro, id_typu, status, czy_balkon)
    VALUES (p_numer_pokoju, p_pietro, p_id_typu, p_status::status_pokoju_enum, p_czy_balkon);
END;
$$;


ALTER PROCEDURE public.dodaj_pokoj(IN p_numer_pokoju character varying, IN p_pietro integer, IN p_id_typu integer, IN p_status character varying, IN p_czy_balkon boolean) OWNER TO postgres;

--
-- TOC entry 285 (class 1255 OID 17323)
-- Name: dodaj_pokoj_do_rezerwacji(integer, integer, integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_pokoj_do_rezerwacji(IN p_id_rezerwacji integer, IN p_id_pokoju integer, IN p_liczba_osob integer)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_data_od       DATE;
    v_data_do       DATE;
    v_id_typu       INT;
    v_max_osob      INT;
    v_cena_za_dobe  NUMERIC(10, 2);
BEGIN
    SELECT r.data_zameldowania_plan, r.data_wymeldowania_plan
    INTO v_data_od, v_data_do
    FROM rezerwacje r
    WHERE r.id_rezerwacji = p_id_rezerwacji;

    IF v_data_od IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono rezerwacji o ID %.', p_id_rezerwacji;
    END IF;

    SELECT p.id_typu, tp.max_osob INTO v_id_typu, v_max_osob
    FROM pokoje p
    JOIN typy_pokoi tp ON tp.id_typu = p.id_typu
    WHERE p.id_pokoju = p_id_pokoju;

    IF p_liczba_osob <= 0 OR p_liczba_osob > v_max_osob THEN
        RAISE EXCEPTION 'Liczba osob (%) przekracza limit pokoju (%).', p_liczba_osob, v_max_osob;
    END IF;

    IF NOT czy_pokoj_dostepny(p_id_pokoju, v_data_od, v_data_do) THEN
        RAISE EXCEPTION 'Pokoj o ID % nie jest dostepny w terminie tej rezerwacji.', p_id_pokoju;
    END IF;

    v_cena_za_dobe := pobierz_cene_sezonowa(v_id_typu, v_data_od);

    INSERT INTO szczegoly_rezerwacji (id_rezerwacji, id_pokoju, liczba_osob, cena_za_dobe)
    VALUES (p_id_rezerwacji, p_id_pokoju, p_liczba_osob, v_cena_za_dobe);
END;
$$;


ALTER PROCEDURE public.dodaj_pokoj_do_rezerwacji(IN p_id_rezerwacji integer, IN p_id_pokoju integer, IN p_liczba_osob integer) OWNER TO postgres;

--
-- TOC entry 277 (class 1255 OID 17311)
-- Name: dodaj_pracownika(character varying, character varying, character varying, character varying, character varying); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_pracownika(IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_login character varying, IN p_rola character varying DEFAULT 'recepcjonista'::character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO pracownicy (imie, nazwisko, email, login, rola)
    VALUES (p_imie, p_nazwisko, p_email, p_login, p_rola::rola_pracownika_enum);
END;
$$;


ALTER PROCEDURE public.dodaj_pracownika(IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_login character varying, IN p_rola character varying) OWNER TO postgres;

--
-- TOC entry 284 (class 1255 OID 17322)
-- Name: dodaj_rezerwacje(integer, integer, date, date, integer, integer, text); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_rezerwacje(IN p_id_goscia integer, IN p_id_pokoju integer, IN p_data_od date, IN p_data_do date, IN p_liczba_osob integer, IN p_id_pracownika integer DEFAULT NULL::integer, IN p_uwagi text DEFAULT NULL::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_nowe_id       INT;
    v_kod           VARCHAR(20);
    v_rabat         NUMERIC(5, 2);
    v_id_typu       INT;
    v_max_osob      INT;
    v_cena_za_dobe  NUMERIC(10, 2);
BEGIN
    IF p_data_do <= p_data_od THEN
        RAISE EXCEPTION 'Data wymeldowania musi byc pozniejsza niz data zameldowania.';
    END IF;

    SELECT g.rabat_staly_procent INTO v_rabat
    FROM goscie g
    WHERE g.id_goscia = p_id_goscia;

    IF v_rabat IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono goscia o ID %.', p_id_goscia;
    END IF;

    SELECT p.id_typu, tp.max_osob INTO v_id_typu, v_max_osob
    FROM pokoje p
    JOIN typy_pokoi tp ON tp.id_typu = p.id_typu
    WHERE p.id_pokoju = p_id_pokoju;

    IF v_id_typu IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono pokoju o ID %.', p_id_pokoju;
    END IF;

    IF p_liczba_osob <= 0 OR p_liczba_osob > v_max_osob THEN
        RAISE EXCEPTION 'Nieprawidlowa liczba osob (%). Maksymalna pojemnosc tego pokoju to %.', p_liczba_osob, v_max_osob;
    END IF;

    IF NOT czy_pokoj_dostepny(p_id_pokoju, p_data_od, p_data_do) THEN
        RAISE EXCEPTION 'Wybrany pokoj jest zajety lub wylaczony z uzytku w podanym terminie.';
    END IF;

    v_cena_za_dobe := pobierz_cene_sezonowa(v_id_typu, p_data_od);
    v_nowe_id := nextval(pg_get_serial_sequence('rezerwacje', 'id_rezerwacji'));
    v_kod := 'RES-' || EXTRACT(YEAR FROM CURRENT_DATE)::INT || '-' || LPAD(v_nowe_id::TEXT, 4, '0');

    INSERT INTO rezerwacje (
        id_rezerwacji, kod_rezerwacji, id_goscia, id_pracownika,
        data_zameldowania_plan, data_wymeldowania_plan,
        status, zastosowany_rabat_procent, uwagi
    ) VALUES (
        v_nowe_id, v_kod, p_id_goscia, p_id_pracownika,
        p_data_od, p_data_do,
        'oczekujaca', v_rabat, NULLIF(p_uwagi, '')
    );

    INSERT INTO szczegoly_rezerwacji (id_rezerwacji, id_pokoju, liczba_osob, cena_za_dobe)
    VALUES (v_nowe_id, p_id_pokoju, p_liczba_osob, v_cena_za_dobe);

    INSERT INTO historia_rezerwacji (id_rezerwacji, id_pracownika, stary_status, nowy_status, powod)
    VALUES (
        v_nowe_id, p_id_pracownika, NULL, 'oczekujaca',
        CASE WHEN p_id_pracownika IS NULL THEN 'Utworzenie rezerwacji online'
             ELSE 'Utworzenie rezerwacji w recepcji' END
    );
END;
$$;


ALTER PROCEDURE public.dodaj_rezerwacje(IN p_id_goscia integer, IN p_id_pokoju integer, IN p_data_od date, IN p_data_do date, IN p_liczba_osob integer, IN p_id_pracownika integer, IN p_uwagi text) OWNER TO postgres;

--
-- TOC entry 253 (class 1255 OID 17298)
-- Name: dodaj_typ_pokoju(character varying, text, integer, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_typ_pokoju(IN p_nazwa character varying, IN p_opis text, IN p_max_osob integer, IN p_cena_bazowa numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO typy_pokoi (nazwa, opis, max_osob, cena_bazowa)
    VALUES (p_nazwa, p_opis, p_max_osob, p_cena_bazowa);
END;
$$;


ALTER PROCEDURE public.dodaj_typ_pokoju(IN p_nazwa character varying, IN p_opis text, IN p_max_osob integer, IN p_cena_bazowa numeric) OWNER TO postgres;

--
-- TOC entry 246 (class 1255 OID 17315)
-- Name: dodaj_usluge(character varying, text, numeric, character varying, boolean); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_usluge(IN p_nazwa character varying, IN p_opis text, IN p_cena numeric, IN p_jednostka character varying DEFAULT 'szt.'::character varying, IN p_czy_dostepna boolean DEFAULT true)
    LANGUAGE plpgsql
    AS $$
BEGIN
    INSERT INTO uslugi_dodatkowe (nazwa, opis, cena, jednostka, czy_dostepna)
    VALUES (p_nazwa, p_opis, p_cena, p_jednostka, p_czy_dostepna);
END;
$$;


ALTER PROCEDURE public.dodaj_usluge(IN p_nazwa character varying, IN p_opis text, IN p_cena numeric, IN p_jednostka character varying, IN p_czy_dostepna boolean) OWNER TO postgres;

--
-- TOC entry 281 (class 1255 OID 17319)
-- Name: dodaj_usluge_do_rezerwacji(integer, integer, integer, date); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.dodaj_usluge_do_rezerwacji(IN p_id_rezerwacji integer, IN p_id_uslugi integer, IN p_ilosc integer DEFAULT 1, IN p_data_realizacji date DEFAULT CURRENT_DATE)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_cena      NUMERIC(10, 2);
    v_dostepna  BOOLEAN;
BEGIN
    SELECT u.cena, u.czy_dostepna INTO v_cena, v_dostepna
    FROM uslugi_dodatkowe u
    WHERE u.id_uslugi = p_id_uslugi;

    IF v_cena IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono uslugi o ID %.', p_id_uslugi;
    END IF;

    IF NOT v_dostepna THEN
        RAISE EXCEPTION 'Wybrana usluga jest aktualnie niedostepna.';
    END IF;

    INSERT INTO rezerwacje_uslugi (id_rezerwacji, id_uslugi, ilosc, cena_jednostkowa, data_realizacji)
    VALUES (p_id_rezerwacji, p_id_uslugi, p_ilosc, v_cena, p_data_realizacji);
END;
$$;


ALTER PROCEDURE public.dodaj_usluge_do_rezerwacji(IN p_id_rezerwacji integer, IN p_id_uslugi integer, IN p_ilosc integer, IN p_data_realizacji date) OWNER TO postgres;

--
-- TOC entry 269 (class 1255 OID 17303)
-- Name: edytuj_cennik(integer, character varying, date, date, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_cennik(IN p_id_cennika integer, IN p_nazwa_sezonu character varying, IN p_data_od date, IN p_data_do date, IN p_mnoznik numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE cenniki_sezonowe
    SET nazwa_sezonu = p_nazwa_sezonu,
        data_od      = p_data_od,
        data_do      = p_data_do,
        mnoznik_ceny = p_mnoznik
    WHERE id_cennika = p_id_cennika;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono cennika o ID %.', p_id_cennika;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_cennik(IN p_id_cennika integer, IN p_nazwa_sezonu character varying, IN p_data_od date, IN p_data_do date, IN p_mnoznik numeric) OWNER TO postgres;

--
-- TOC entry 250 (class 1255 OID 17295)
-- Name: edytuj_goscia(integer, character varying, character varying, character varying, character varying, character varying, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_goscia(IN p_id_goscia integer, IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_telefon character varying, IN p_nr_dokumentu character varying, IN p_rabat numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE goscie
    SET imie                = p_imie,
        nazwisko            = p_nazwisko,
        email               = p_email,
        telefon             = p_telefon,
        nr_dokumentu        = NULLIF(p_nr_dokumentu, ''),
        rabat_staly_procent = p_rabat
    WHERE id_goscia = p_id_goscia;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono goscia o ID %.', p_id_goscia;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_goscia(IN p_id_goscia integer, IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_telefon character varying, IN p_nr_dokumentu character varying, IN p_rabat numeric) OWNER TO postgres;

--
-- TOC entry 274 (class 1255 OID 17308)
-- Name: edytuj_pokoj(integer, character varying, integer, integer, character varying, boolean); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_pokoj(IN p_id_pokoju integer, IN p_numer_pokoju character varying, IN p_pietro integer, IN p_id_typu integer, IN p_status character varying, IN p_czy_balkon boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE pokoje
    SET numer_pokoju = p_numer_pokoju,
        pietro       = p_pietro,
        id_typu      = p_id_typu,
        status       = p_status::status_pokoju_enum,
        czy_balkon   = p_czy_balkon
    WHERE id_pokoju = p_id_pokoju;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono pokoju o ID %.', p_id_pokoju;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_pokoj(IN p_id_pokoju integer, IN p_numer_pokoju character varying, IN p_pietro integer, IN p_id_typu integer, IN p_status character varying, IN p_czy_balkon boolean) OWNER TO postgres;

--
-- TOC entry 243 (class 1255 OID 17312)
-- Name: edytuj_pracownika(integer, character varying, character varying, character varying, character varying, boolean); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_pracownika(IN p_id_pracownika integer, IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_rola character varying, IN p_czy_aktywny boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE pracownicy
    SET imie        = p_imie,
        nazwisko    = p_nazwisko,
        email       = p_email,
        rola        = p_rola::rola_pracownika_enum,
        czy_aktywny = p_czy_aktywny
    WHERE id_pracownika = p_id_pracownika;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono pracownika o ID %.', p_id_pracownika;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_pracownika(IN p_id_pracownika integer, IN p_imie character varying, IN p_nazwisko character varying, IN p_email character varying, IN p_rola character varying, IN p_czy_aktywny boolean) OWNER TO postgres;

--
-- TOC entry 291 (class 1255 OID 17329)
-- Name: edytuj_status_platnosci(integer, character varying); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_status_platnosci(IN p_id_platnosci integer, IN p_nowy_status character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE platnosci
    SET status = p_nowy_status::status_platnosci_enum
    WHERE id_platnosci = p_id_platnosci;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono platnosci o ID %.', p_id_platnosci;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_status_platnosci(IN p_id_platnosci integer, IN p_nowy_status character varying) OWNER TO postgres;

--
-- TOC entry 286 (class 1255 OID 17324)
-- Name: edytuj_status_rezerwacji(integer, character varying, integer, text); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_status_rezerwacji(IN p_id_rezerwacji integer, IN p_nowy_status character varying, IN p_id_pracownika integer DEFAULT NULL::integer, IN p_powod text DEFAULT NULL::text)
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_stary_status status_rezerwacji_enum;
    v_nowy_enum    status_rezerwacji_enum := p_nowy_status::status_rezerwacji_enum;
BEGIN
    SELECT r.status INTO v_stary_status
    FROM rezerwacje r
    WHERE r.id_rezerwacji = p_id_rezerwacji;

    IF v_stary_status IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono rezerwacji o ID %.', p_id_rezerwacji;
    END IF;

    IF v_stary_status = v_nowy_enum THEN
        RETURN;
    END IF;

    UPDATE rezerwacje
    SET status = v_nowy_enum,
        czas_check_in = CASE
            WHEN v_nowy_enum = 'zameldowana' THEN COALESCE(czas_check_in, CURRENT_TIMESTAMP)
            ELSE czas_check_in
        END,
        czas_check_out = CASE
            WHEN v_nowy_enum = 'wymeldowana' THEN COALESCE(czas_check_out, CURRENT_TIMESTAMP)
            ELSE czas_check_out
        END
    WHERE id_rezerwacji = p_id_rezerwacji;

    -- Automatyczna aktualizacja statusu pokoi przy meldunku i wymeldowaniu
    IF v_nowy_enum = 'zameldowana' THEN
        UPDATE pokoje
        SET status = 'zajety'
        WHERE id_pokoju IN (
            SELECT sr.id_pokoju FROM szczegoly_rezerwacji sr WHERE sr.id_rezerwacji = p_id_rezerwacji
        );
    ELSIF v_nowy_enum = 'wymeldowana' THEN
        UPDATE pokoje
        SET status = 'sprzatanie'
        WHERE id_pokoju IN (
            SELECT sr.id_pokoju FROM szczegoly_rezerwacji sr WHERE sr.id_rezerwacji = p_id_rezerwacji
        );
    END IF;

    INSERT INTO historia_rezerwacji (id_rezerwacji, id_pracownika, stary_status, nowy_status, powod)
    VALUES (
        p_id_rezerwacji, p_id_pracownika, v_stary_status, v_nowy_enum,
        COALESCE(NULLIF(p_powod, ''), 'Zmiana statusu rezerwacji na: ' || p_nowy_status)
    );
END;
$$;


ALTER PROCEDURE public.edytuj_status_rezerwacji(IN p_id_rezerwacji integer, IN p_nowy_status character varying, IN p_id_pracownika integer, IN p_powod text) OWNER TO postgres;

--
-- TOC entry 254 (class 1255 OID 17299)
-- Name: edytuj_typ_pokoju(integer, character varying, text, integer, numeric); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_typ_pokoju(IN p_id_typu integer, IN p_nazwa character varying, IN p_opis text, IN p_max_osob integer, IN p_cena_bazowa numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE typy_pokoi
    SET nazwa       = p_nazwa,
        opis        = p_opis,
        max_osob    = p_max_osob,
        cena_bazowa = p_cena_bazowa
    WHERE id_typu = p_id_typu;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono typu pokoju o ID %.', p_id_typu;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_typ_pokoju(IN p_id_typu integer, IN p_nazwa character varying, IN p_opis text, IN p_max_osob integer, IN p_cena_bazowa numeric) OWNER TO postgres;

--
-- TOC entry 278 (class 1255 OID 17316)
-- Name: edytuj_usluge(integer, character varying, text, numeric, character varying, boolean); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.edytuj_usluge(IN p_id_uslugi integer, IN p_nazwa character varying, IN p_opis text, IN p_cena numeric, IN p_jednostka character varying, IN p_czy_dostepna boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    UPDATE uslugi_dodatkowe
    SET nazwa        = p_nazwa,
        opis         = p_opis,
        cena         = p_cena,
        jednostka    = p_jednostka,
        czy_dostepna = p_czy_dostepna
    WHERE id_uslugi = p_id_uslugi;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono uslugi o ID %.', p_id_uslugi;
    END IF;
END;
$$;


ALTER PROCEDURE public.edytuj_usluge(IN p_id_uslugi integer, IN p_nazwa character varying, IN p_opis text, IN p_cena numeric, IN p_jednostka character varying, IN p_czy_dostepna boolean) OWNER TO postgres;

--
-- TOC entry 247 (class 1255 OID 17292)
-- Name: oblicz_koszt_pobytu(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.oblicz_koszt_pobytu(p_id_rezerwacji integer) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_liczba_dob    INT;
    v_rabat         NUMERIC(5, 2);
    v_noclegi       NUMERIC(10, 2);
    v_uslugi        NUMERIC(10, 2);
BEGIN
    SELECT (r.data_wymeldowania_plan - r.data_zameldowania_plan),
           r.zastosowany_rabat_procent
    INTO v_liczba_dob, v_rabat
    FROM rezerwacje r
    WHERE r.id_rezerwacji = p_id_rezerwacji;

    IF v_liczba_dob IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono rezerwacji o ID %.', p_id_rezerwacji;
    END IF;

    SELECT COALESCE(SUM(sr.cena_za_dobe), 0) * v_liczba_dob
    INTO v_noclegi
    FROM szczegoly_rezerwacji sr
    WHERE sr.id_rezerwacji = p_id_rezerwacji;

    v_noclegi := ROUND(v_noclegi * (1 - v_rabat / 100.0), 2);

    SELECT COALESCE(SUM(ru.ilosc * ru.cena_jednostkowa), 0)
    INTO v_uslugi
    FROM rezerwacje_uslugi ru
    WHERE ru.id_rezerwacji = p_id_rezerwacji;

    RETURN ROUND(v_noclegi + v_uslugi, 2);
END;
$$;


ALTER FUNCTION public.oblicz_koszt_pobytu(p_id_rezerwacji integer) OWNER TO postgres;

--
-- TOC entry 241 (class 1255 OID 17290)
-- Name: pobierz_cene_sezonowa(integer, date); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_cene_sezonowa(p_id_typu integer, p_data date) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
DECLARE
    v_cena_bazowa NUMERIC(10, 2);
    v_mnoznik     NUMERIC(4, 2) := 1.00;
BEGIN
    SELECT tp.cena_bazowa INTO v_cena_bazowa
    FROM typy_pokoi tp
    WHERE tp.id_typu = p_id_typu;

    IF v_cena_bazowa IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono typu pokoju o ID %.', p_id_typu;
    END IF;

    SELECT COALESCE(MAX(cs.mnoznik_ceny), 1.00) INTO v_mnoznik
    FROM cenniki_sezonowe cs
    WHERE cs.id_typu = p_id_typu
      AND p_data BETWEEN cs.data_od AND cs.data_do;

    RETURN ROUND(v_cena_bazowa * v_mnoznik, 2);
END;
$$;


ALTER FUNCTION public.pobierz_cene_sezonowa(p_id_typu integer, p_data date) OWNER TO postgres;

--
-- TOC entry 260 (class 1255 OID 17301)
-- Name: pobierz_cenniki(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_cenniki() RETURNS TABLE(id_cennika integer, id_typu integer, typ_pokoju character varying, nazwa_sezonu character varying, data_od date, data_do date, mnoznik_ceny numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT cs.id_cennika, cs.id_typu, tp.nazwa, cs.nazwa_sezonu,
           cs.data_od, cs.data_do, cs.mnoznik_ceny
    FROM cenniki_sezonowe cs
    JOIN typy_pokoi tp ON tp.id_typu = cs.id_typu
    ORDER BY cs.data_od DESC, tp.nazwa;
END;
$$;


ALTER FUNCTION public.pobierz_cenniki() OWNER TO postgres;

--
-- TOC entry 248 (class 1255 OID 17293)
-- Name: pobierz_gosci(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_gosci() RETURNS TABLE(id_goscia integer, imie character varying, nazwisko character varying, email character varying, telefon character varying, nr_dokumentu character varying, rabat_staly_procent numeric, data_rejestracji timestamp without time zone)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT g.id_goscia, g.imie, g.nazwisko, g.email, g.telefon,
           g.nr_dokumentu, g.rabat_staly_procent, g.data_rejestracji
    FROM goscie g
    ORDER BY g.id_goscia DESC;
END;
$$;


ALTER FUNCTION public.pobierz_gosci() OWNER TO postgres;

--
-- TOC entry 288 (class 1255 OID 17326)
-- Name: pobierz_historie_rezerwacji(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_historie_rezerwacji(p_id_rezerwacji integer DEFAULT NULL::integer) RETURNS TABLE(id_historii integer, kod_rezerwacji character varying, pracownik text, stary_status character varying, nowy_status character varying, data_zmiany timestamp without time zone, powod text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT h.id_historii,
           r.kod_rezerwacji,
           COALESCE(pr.imie || ' ' || pr.nazwisko, 'System / Online')::TEXT,
           h.stary_status::VARCHAR,
           h.nowy_status::VARCHAR,
           h.data_zmiany,
           h.powod
    FROM historia_rezerwacji h
    JOIN rezerwacje r ON r.id_rezerwacji = h.id_rezerwacji
    LEFT JOIN pracownicy pr ON pr.id_pracownika = h.id_pracownika
    WHERE p_id_rezerwacji IS NULL OR h.id_rezerwacji = p_id_rezerwacji
    ORDER BY h.data_zmiany DESC, h.id_historii DESC;
END;
$$;


ALTER FUNCTION public.pobierz_historie_rezerwacji(p_id_rezerwacji integer) OWNER TO postgres;

--
-- TOC entry 289 (class 1255 OID 17327)
-- Name: pobierz_platnosci(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_platnosci(p_id_rezerwacji integer DEFAULT NULL::integer) RETURNS TABLE(id_platnosci integer, id_rezerwacji integer, kod_rezerwacji character varying, kwota numeric, data_platnosci timestamp without time zone, metoda character varying, status character varying, czy_zaliczka boolean, nr_transakcji character varying)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT pl.id_platnosci, pl.id_rezerwacji, r.kod_rezerwacji, pl.kwota,
           pl.data_platnosci, pl.metoda::VARCHAR, pl.status::VARCHAR,
           pl.czy_zaliczka, pl.nr_transakcji
    FROM platnosci pl
    JOIN rezerwacje r ON r.id_rezerwacji = pl.id_rezerwacji
    WHERE p_id_rezerwacji IS NULL OR pl.id_rezerwacji = p_id_rezerwacji
    ORDER BY pl.data_platnosci DESC;
END;
$$;


ALTER FUNCTION public.pobierz_platnosci(p_id_rezerwacji integer) OWNER TO postgres;

--
-- TOC entry 271 (class 1255 OID 17305)
-- Name: pobierz_pokoje(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_pokoje() RETURNS TABLE(id_pokoju integer, numer_pokoju character varying, pietro integer, id_typu integer, typ_pokoju character varying, max_osob integer, cena_bazowa numeric, status character varying, czy_balkon boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT p.id_pokoju, p.numer_pokoju, p.pietro, p.id_typu,
           tp.nazwa, tp.max_osob, tp.cena_bazowa,
           p.status::VARCHAR, p.czy_balkon
    FROM pokoje p
    JOIN typy_pokoi tp ON tp.id_typu = p.id_typu
    ORDER BY p.numer_pokoju ASC;
END;
$$;


ALTER FUNCTION public.pobierz_pokoje() OWNER TO postgres;

--
-- TOC entry 276 (class 1255 OID 17310)
-- Name: pobierz_pracownikow(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_pracownikow() RETURNS TABLE(id_pracownika integer, imie character varying, nazwisko character varying, email character varying, login character varying, rola character varying, czy_aktywny boolean, data_zatrudnienia date)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT pr.id_pracownika, pr.imie, pr.nazwisko, pr.email, pr.login,
           pr.rola::VARCHAR, pr.czy_aktywny, pr.data_zatrudnienia
    FROM pracownicy pr
    ORDER BY pr.id_pracownika ASC;
END;
$$;


ALTER FUNCTION public.pobierz_pracownikow() OWNER TO postgres;

--
-- TOC entry 283 (class 1255 OID 17321)
-- Name: pobierz_rezerwacje(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_rezerwacje() RETURNS TABLE(id_rezerwacji integer, kod_rezerwacji character varying, gosc text, pokoje_lista text, data_zameldowania_plan date, data_wymeldowania_plan date, status character varying, rabat_procent numeric, koszt_calkowity numeric, wplacono numeric, uwagi text)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT r.id_rezerwacji,
           r.kod_rezerwacji,
           (g.imie || ' ' || g.nazwisko)::TEXT,
           COALESCE(
               (SELECT STRING_AGG(p.numer_pokoju, ', ' ORDER BY p.numer_pokoju)
                FROM szczegoly_rezerwacji sr
                JOIN pokoje p ON p.id_pokoju = sr.id_pokoju
                WHERE sr.id_rezerwacji = r.id_rezerwacji),
               '-'
           )::TEXT,
           r.data_zameldowania_plan,
           r.data_wymeldowania_plan,
           r.status::VARCHAR,
           r.zastosowany_rabat_procent,
           oblicz_koszt_pobytu(r.id_rezerwacji),
           COALESCE(
               (SELECT SUM(pl.kwota)
                FROM platnosci pl
                WHERE pl.id_rezerwacji = r.id_rezerwacji AND pl.status = 'oplacona'),
               0.00
           )::NUMERIC(10, 2),
           r.uwagi
    FROM rezerwacje r
    JOIN goscie g ON g.id_goscia = r.id_goscia
    ORDER BY r.id_rezerwacji DESC;
END;
$$;


ALTER FUNCTION public.pobierz_rezerwacje() OWNER TO postgres;

--
-- TOC entry 252 (class 1255 OID 17297)
-- Name: pobierz_typy_pokoi(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_typy_pokoi() RETURNS TABLE(id_typu integer, nazwa character varying, opis text, max_osob integer, cena_bazowa numeric)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT tp.id_typu, tp.nazwa, tp.opis, tp.max_osob, tp.cena_bazowa
    FROM typy_pokoi tp
    ORDER BY tp.cena_bazowa ASC;
END;
$$;


ALTER FUNCTION public.pobierz_typy_pokoi() OWNER TO postgres;

--
-- TOC entry 245 (class 1255 OID 17314)
-- Name: pobierz_uslugi(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_uslugi() RETURNS TABLE(id_uslugi integer, nazwa character varying, opis text, cena numeric, jednostka character varying, czy_dostepna boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT u.id_uslugi, u.nazwa, u.opis, u.cena, u.jednostka, u.czy_dostepna
    FROM uslugi_dodatkowe u
    ORDER BY u.id_uslugi ASC;
END;
$$;


ALTER FUNCTION public.pobierz_uslugi() OWNER TO postgres;

--
-- TOC entry 280 (class 1255 OID 17318)
-- Name: pobierz_uslugi_rezerwacji(integer); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_uslugi_rezerwacji(p_id_rezerwacji integer) RETURNS TABLE(id_rez_uslugi integer, nazwa_uslugi character varying, ilosc integer, cena_jednostkowa numeric, wartosc numeric, data_realizacji date)
    LANGUAGE plpgsql
    AS $$
BEGIN
    RETURN QUERY
    SELECT ru.id_rez_uslugi, u.nazwa, ru.ilosc, ru.cena_jednostkowa,
           ROUND(ru.ilosc * ru.cena_jednostkowa, 2), ru.data_realizacji
    FROM rezerwacje_uslugi ru
    JOIN uslugi_dodatkowe u ON u.id_uslugi = ru.id_uslugi
    WHERE ru.id_rezerwacji = p_id_rezerwacji
    ORDER BY ru.id_rez_uslugi ASC;
END;
$$;


ALTER FUNCTION public.pobierz_uslugi_rezerwacji(p_id_rezerwacji integer) OWNER TO postgres;

--
-- TOC entry 272 (class 1255 OID 17306)
-- Name: pobierz_wolne_pokoje(date, date); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.pobierz_wolne_pokoje(p_data_od date, p_data_do date) RETURNS TABLE(id_pokoju integer, numer_pokoju character varying, pietro integer, typ_pokoju character varying, max_osob integer, cena_za_dobe numeric, czy_balkon boolean)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF p_data_do <= p_data_od THEN
        RAISE EXCEPTION 'Data wymeldowania musi byc pozniejsza niz data zameldowania.';
    END IF;

    RETURN QUERY
    SELECT p.id_pokoju, p.numer_pokoju, p.pietro, tp.nazwa, tp.max_osob,
           pobierz_cene_sezonowa(p.id_typu, p_data_od), p.czy_balkon
    FROM pokoje p
    JOIN typy_pokoi tp ON tp.id_typu = p.id_typu
    WHERE czy_pokoj_dostepny(p.id_pokoju, p_data_od, p_data_do) = TRUE
    ORDER BY tp.cena_bazowa ASC, p.numer_pokoju ASC;
END;
$$;


ALTER FUNCTION public.pobierz_wolne_pokoje(p_data_od date, p_data_do date) OWNER TO postgres;

--
-- TOC entry 270 (class 1255 OID 17304)
-- Name: usun_cennik(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_cennik(IN p_id_cennika integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM cenniki_sezonowe WHERE id_cennika = p_id_cennika;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono cennika o ID %.', p_id_cennika;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_cennik(IN p_id_cennika integer) OWNER TO postgres;

--
-- TOC entry 251 (class 1255 OID 17296)
-- Name: usun_goscia(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_goscia(IN p_id_goscia integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM rezerwacje WHERE id_goscia = p_id_goscia) THEN
        RAISE EXCEPTION 'Nie mozna usunac goscia o ID %, poniewaz ma przypisane rezerwacje.', p_id_goscia;
    END IF;

    DELETE FROM goscie WHERE id_goscia = p_id_goscia;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono goscia o ID %.', p_id_goscia;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_goscia(IN p_id_goscia integer) OWNER TO postgres;

--
-- TOC entry 292 (class 1255 OID 17330)
-- Name: usun_platnosc(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_platnosc(IN p_id_platnosci integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM platnosci WHERE id_platnosci = p_id_platnosci;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono platnosci o ID %.', p_id_platnosci;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_platnosc(IN p_id_platnosci integer) OWNER TO postgres;

--
-- TOC entry 275 (class 1255 OID 17309)
-- Name: usun_pokoj(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_pokoj(IN p_id_pokoju integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM szczegoly_rezerwacji WHERE id_pokoju = p_id_pokoju) THEN
        RAISE EXCEPTION 'Nie mozna usunac pokoju o ID %, poniewaz widnieje w historii rezerwacji.', p_id_pokoju;
    END IF;

    DELETE FROM pokoje WHERE id_pokoju = p_id_pokoju;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono pokoju o ID %.', p_id_pokoju;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_pokoj(IN p_id_pokoju integer) OWNER TO postgres;

--
-- TOC entry 244 (class 1255 OID 17313)
-- Name: usun_pracownika(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_pracownika(IN p_id_pracownika integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM pracownicy WHERE id_pracownika = p_id_pracownika;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono pracownika o ID %.', p_id_pracownika;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_pracownika(IN p_id_pracownika integer) OWNER TO postgres;

--
-- TOC entry 287 (class 1255 OID 17325)
-- Name: usun_rezerwacje(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_rezerwacje(IN p_id_rezerwacji integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM platnosci WHERE id_rezerwacji = p_id_rezerwacji) THEN
        RAISE EXCEPTION 'Nie mozna usunac rezerwacji o ID %, poniewaz ma zapisane platnosci. Zamiast tego zmien jej status na anulowana.', p_id_rezerwacji;
    END IF;

    DELETE FROM rezerwacje WHERE id_rezerwacji = p_id_rezerwacji;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono rezerwacji o ID %.', p_id_rezerwacji;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_rezerwacje(IN p_id_rezerwacji integer) OWNER TO postgres;

--
-- TOC entry 255 (class 1255 OID 17300)
-- Name: usun_typ_pokoju(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_typ_pokoju(IN p_id_typu integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM pokoje WHERE id_typu = p_id_typu) THEN
        RAISE EXCEPTION 'Nie mozna usunac typu pokoju o ID %, poniewaz istnieja pokoje tego typu.', p_id_typu;
    END IF;

    DELETE FROM typy_pokoi WHERE id_typu = p_id_typu;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono typu pokoju o ID %.', p_id_typu;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_typ_pokoju(IN p_id_typu integer) OWNER TO postgres;

--
-- TOC entry 279 (class 1255 OID 17317)
-- Name: usun_usluge(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_usluge(IN p_id_uslugi integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM rezerwacje_uslugi WHERE id_uslugi = p_id_uslugi) THEN
        RAISE EXCEPTION 'Nie mozna usunac uslugi o ID %, poniewaz zostala juz zamowiona w rezerwacjach.', p_id_uslugi;
    END IF;

    DELETE FROM uslugi_dodatkowe WHERE id_uslugi = p_id_uslugi;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono uslugi o ID %.', p_id_uslugi;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_usluge(IN p_id_uslugi integer) OWNER TO postgres;

--
-- TOC entry 282 (class 1255 OID 17320)
-- Name: usun_usluge_z_rezerwacji(integer); Type: PROCEDURE; Schema: public; Owner: postgres
--

CREATE PROCEDURE public.usun_usluge_z_rezerwacji(IN p_id_rez_uslugi integer)
    LANGUAGE plpgsql
    AS $$
BEGIN
    DELETE FROM rezerwacje_uslugi WHERE id_rez_uslugi = p_id_rez_uslugi;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Nie znaleziono pozycji uslugi o ID %.', p_id_rez_uslugi;
    END IF;
END;
$$;


ALTER PROCEDURE public.usun_usluge_z_rezerwacji(IN p_id_rez_uslugi integer) OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- TOC entry 222 (class 1259 OID 17039)
-- Name: cenniki_sezonowe; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.cenniki_sezonowe (
    id_cennika integer NOT NULL,
    id_typu integer NOT NULL,
    nazwa_sezonu character varying(60) NOT NULL,
    data_od date NOT NULL,
    data_do date NOT NULL,
    mnoznik_ceny numeric(4,2) DEFAULT 1.00 NOT NULL,
    CONSTRAINT cenniki_sezonowe_mnoznik_ceny_check CHECK ((mnoznik_ceny > (0)::numeric)),
    CONSTRAINT chk_cennik_daty CHECK ((data_do >= data_od))
);


ALTER TABLE public.cenniki_sezonowe OWNER TO postgres;

--
-- TOC entry 221 (class 1259 OID 17038)
-- Name: cenniki_sezonowe_id_cennika_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.cenniki_sezonowe_id_cennika_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.cenniki_sezonowe_id_cennika_seq OWNER TO postgres;

--
-- TOC entry 5244 (class 0 OID 0)
-- Dependencies: 221
-- Name: cenniki_sezonowe_id_cennika_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.cenniki_sezonowe_id_cennika_seq OWNED BY public.cenniki_sezonowe.id_cennika;


--
-- TOC entry 226 (class 1259 OID 17083)
-- Name: goscie; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.goscie (
    id_goscia integer NOT NULL,
    imie character varying(50) NOT NULL,
    nazwisko character varying(60) NOT NULL,
    email character varying(100) NOT NULL,
    telefon character varying(20) NOT NULL,
    nr_dokumentu character varying(30),
    rabat_staly_procent numeric(5,2) DEFAULT 0.00 NOT NULL,
    data_rejestracji timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    CONSTRAINT chk_gosc_email CHECK (((email)::text ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'::text)),
    CONSTRAINT goscie_rabat_staly_procent_check CHECK (((rabat_staly_procent >= (0)::numeric) AND (rabat_staly_procent <= (50)::numeric)))
);


ALTER TABLE public.goscie OWNER TO postgres;

--
-- TOC entry 225 (class 1259 OID 17082)
-- Name: goscie_id_goscia_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.goscie_id_goscia_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.goscie_id_goscia_seq OWNER TO postgres;

--
-- TOC entry 5245 (class 0 OID 0)
-- Dependencies: 225
-- Name: goscie_id_goscia_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.goscie_id_goscia_seq OWNED BY public.goscie.id_goscia;


--
-- TOC entry 240 (class 1259 OID 17258)
-- Name: historia_rezerwacji; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.historia_rezerwacji (
    id_historii integer NOT NULL,
    id_rezerwacji integer NOT NULL,
    id_pracownika integer,
    stary_status public.status_rezerwacji_enum,
    nowy_status public.status_rezerwacji_enum NOT NULL,
    data_zmiany timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    powod text
);


ALTER TABLE public.historia_rezerwacji OWNER TO postgres;

--
-- TOC entry 239 (class 1259 OID 17257)
-- Name: historia_rezerwacji_id_historii_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.historia_rezerwacji_id_historii_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.historia_rezerwacji_id_historii_seq OWNER TO postgres;

--
-- TOC entry 5246 (class 0 OID 0)
-- Dependencies: 239
-- Name: historia_rezerwacji_id_historii_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.historia_rezerwacji_id_historii_seq OWNED BY public.historia_rezerwacji.id_historii;


--
-- TOC entry 238 (class 1259 OID 17233)
-- Name: platnosci; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.platnosci (
    id_platnosci integer NOT NULL,
    id_rezerwacji integer NOT NULL,
    kwota numeric(10,2) NOT NULL,
    data_platnosci timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    metoda public.metoda_platnosci_enum NOT NULL,
    status public.status_platnosci_enum DEFAULT 'oczekujaca'::public.status_platnosci_enum NOT NULL,
    czy_zaliczka boolean DEFAULT false NOT NULL,
    nr_transakcji character varying(100),
    CONSTRAINT platnosci_kwota_check CHECK ((kwota > (0)::numeric))
);


ALTER TABLE public.platnosci OWNER TO postgres;

--
-- TOC entry 237 (class 1259 OID 17232)
-- Name: platnosci_id_platnosci_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.platnosci_id_platnosci_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.platnosci_id_platnosci_seq OWNER TO postgres;

--
-- TOC entry 5247 (class 0 OID 0)
-- Dependencies: 237
-- Name: platnosci_id_platnosci_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.platnosci_id_platnosci_seq OWNED BY public.platnosci.id_platnosci;


--
-- TOC entry 224 (class 1259 OID 17060)
-- Name: pokoje; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.pokoje (
    id_pokoju integer NOT NULL,
    numer_pokoju character varying(10) NOT NULL,
    pietro integer NOT NULL,
    id_typu integer NOT NULL,
    status public.status_pokoju_enum DEFAULT 'dostepny'::public.status_pokoju_enum NOT NULL,
    czy_balkon boolean DEFAULT false NOT NULL,
    CONSTRAINT pokoje_pietro_check CHECK ((pietro >= 0))
);


ALTER TABLE public.pokoje OWNER TO postgres;

--
-- TOC entry 223 (class 1259 OID 17059)
-- Name: pokoje_id_pokoju_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.pokoje_id_pokoju_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.pokoje_id_pokoju_seq OWNER TO postgres;

--
-- TOC entry 5248 (class 0 OID 0)
-- Dependencies: 223
-- Name: pokoje_id_pokoju_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.pokoje_id_pokoju_seq OWNED BY public.pokoje.id_pokoju;


--
-- TOC entry 228 (class 1259 OID 17105)
-- Name: pracownicy; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.pracownicy (
    id_pracownika integer NOT NULL,
    imie character varying(50) NOT NULL,
    nazwisko character varying(60) NOT NULL,
    email character varying(100) NOT NULL,
    login character varying(50) NOT NULL,
    rola public.rola_pracownika_enum DEFAULT 'recepcjonista'::public.rola_pracownika_enum NOT NULL,
    czy_aktywny boolean DEFAULT true NOT NULL,
    data_zatrudnienia date DEFAULT CURRENT_DATE NOT NULL,
    CONSTRAINT chk_pracownik_email CHECK (((email)::text ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'::text))
);


ALTER TABLE public.pracownicy OWNER TO postgres;

--
-- TOC entry 227 (class 1259 OID 17104)
-- Name: pracownicy_id_pracownika_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.pracownicy_id_pracownika_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.pracownicy_id_pracownika_seq OWNER TO postgres;

--
-- TOC entry 5249 (class 0 OID 0)
-- Dependencies: 227
-- Name: pracownicy_id_pracownika_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.pracownicy_id_pracownika_seq OWNED BY public.pracownicy.id_pracownika;


--
-- TOC entry 230 (class 1259 OID 17128)
-- Name: rezerwacje; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.rezerwacje (
    id_rezerwacji integer NOT NULL,
    kod_rezerwacji character varying(20) NOT NULL,
    id_goscia integer NOT NULL,
    id_pracownika integer,
    data_utworzenia timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    data_zameldowania_plan date NOT NULL,
    data_wymeldowania_plan date NOT NULL,
    czas_check_in timestamp without time zone,
    czas_check_out timestamp without time zone,
    status public.status_rezerwacji_enum DEFAULT 'oczekujaca'::public.status_rezerwacji_enum NOT NULL,
    zastosowany_rabat_procent numeric(5,2) DEFAULT 0.00 NOT NULL,
    uwagi text,
    CONSTRAINT chk_rezerwacja_daty CHECK ((data_wymeldowania_plan > data_zameldowania_plan)),
    CONSTRAINT chk_rezerwacja_faktyczny_pobyt CHECK (((czas_check_out IS NULL) OR (czas_check_in IS NULL) OR (czas_check_out >= czas_check_in))),
    CONSTRAINT rezerwacje_zastosowany_rabat_procent_check CHECK (((zastosowany_rabat_procent >= (0)::numeric) AND (zastosowany_rabat_procent <= (100)::numeric)))
);


ALTER TABLE public.rezerwacje OWNER TO postgres;

--
-- TOC entry 229 (class 1259 OID 17127)
-- Name: rezerwacje_id_rezerwacji_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.rezerwacje_id_rezerwacji_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.rezerwacje_id_rezerwacji_seq OWNER TO postgres;

--
-- TOC entry 5250 (class 0 OID 0)
-- Dependencies: 229
-- Name: rezerwacje_id_rezerwacji_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.rezerwacje_id_rezerwacji_seq OWNED BY public.rezerwacje.id_rezerwacji;


--
-- TOC entry 236 (class 1259 OID 17208)
-- Name: rezerwacje_uslugi; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.rezerwacje_uslugi (
    id_rez_uslugi integer NOT NULL,
    id_rezerwacji integer NOT NULL,
    id_uslugi integer NOT NULL,
    ilosc integer DEFAULT 1 NOT NULL,
    cena_jednostkowa numeric(10,2) NOT NULL,
    data_realizacji date,
    CONSTRAINT rezerwacje_uslugi_cena_jednostkowa_check CHECK ((cena_jednostkowa >= (0)::numeric)),
    CONSTRAINT rezerwacje_uslugi_ilosc_check CHECK ((ilosc > 0))
);


ALTER TABLE public.rezerwacje_uslugi OWNER TO postgres;

--
-- TOC entry 235 (class 1259 OID 17207)
-- Name: rezerwacje_uslugi_id_rez_uslugi_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.rezerwacje_uslugi_id_rez_uslugi_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.rezerwacje_uslugi_id_rez_uslugi_seq OWNER TO postgres;

--
-- TOC entry 5251 (class 0 OID 0)
-- Dependencies: 235
-- Name: rezerwacje_uslugi_id_rez_uslugi_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.rezerwacje_uslugi_id_rez_uslugi_seq OWNED BY public.rezerwacje_uslugi.id_rez_uslugi;


--
-- TOC entry 232 (class 1259 OID 17163)
-- Name: szczegoly_rezerwacji; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.szczegoly_rezerwacji (
    id_szczegolu integer NOT NULL,
    id_rezerwacji integer NOT NULL,
    id_pokoju integer NOT NULL,
    liczba_osob integer NOT NULL,
    cena_za_dobe numeric(10,2) NOT NULL,
    CONSTRAINT szczegoly_rezerwacji_cena_za_dobe_check CHECK ((cena_za_dobe >= (0)::numeric)),
    CONSTRAINT szczegoly_rezerwacji_liczba_osob_check CHECK ((liczba_osob > 0))
);


ALTER TABLE public.szczegoly_rezerwacji OWNER TO postgres;

--
-- TOC entry 231 (class 1259 OID 17162)
-- Name: szczegoly_rezerwacji_id_szczegolu_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.szczegoly_rezerwacji_id_szczegolu_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.szczegoly_rezerwacji_id_szczegolu_seq OWNER TO postgres;

--
-- TOC entry 5252 (class 0 OID 0)
-- Dependencies: 231
-- Name: szczegoly_rezerwacji_id_szczegolu_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.szczegoly_rezerwacji_id_szczegolu_seq OWNED BY public.szczegoly_rezerwacji.id_szczegolu;


--
-- TOC entry 220 (class 1259 OID 17022)
-- Name: typy_pokoi; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.typy_pokoi (
    id_typu integer NOT NULL,
    nazwa character varying(50) NOT NULL,
    opis text,
    max_osob integer NOT NULL,
    cena_bazowa numeric(10,2) NOT NULL,
    CONSTRAINT typy_pokoi_cena_bazowa_check CHECK ((cena_bazowa > (0)::numeric)),
    CONSTRAINT typy_pokoi_max_osob_check CHECK ((max_osob > 0))
);


ALTER TABLE public.typy_pokoi OWNER TO postgres;

--
-- TOC entry 219 (class 1259 OID 17021)
-- Name: typy_pokoi_id_typu_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.typy_pokoi_id_typu_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.typy_pokoi_id_typu_seq OWNER TO postgres;

--
-- TOC entry 5253 (class 0 OID 0)
-- Dependencies: 219
-- Name: typy_pokoi_id_typu_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.typy_pokoi_id_typu_seq OWNED BY public.typy_pokoi.id_typu;


--
-- TOC entry 234 (class 1259 OID 17189)
-- Name: uslugi_dodatkowe; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.uslugi_dodatkowe (
    id_uslugi integer NOT NULL,
    nazwa character varying(80) NOT NULL,
    opis text,
    cena numeric(10,2) NOT NULL,
    jednostka character varying(30) DEFAULT 'szt.'::character varying NOT NULL,
    czy_dostepna boolean DEFAULT true NOT NULL,
    CONSTRAINT uslugi_dodatkowe_cena_check CHECK ((cena >= (0)::numeric))
);


ALTER TABLE public.uslugi_dodatkowe OWNER TO postgres;

--
-- TOC entry 233 (class 1259 OID 17188)
-- Name: uslugi_dodatkowe_id_uslugi_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.uslugi_dodatkowe_id_uslugi_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.uslugi_dodatkowe_id_uslugi_seq OWNER TO postgres;

--
-- TOC entry 5254 (class 0 OID 0)
-- Dependencies: 233
-- Name: uslugi_dodatkowe_id_uslugi_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.uslugi_dodatkowe_id_uslugi_seq OWNED BY public.uslugi_dodatkowe.id_uslugi;


--
-- TOC entry 4963 (class 2604 OID 17042)
-- Name: cenniki_sezonowe id_cennika; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cenniki_sezonowe ALTER COLUMN id_cennika SET DEFAULT nextval('public.cenniki_sezonowe_id_cennika_seq'::regclass);


--
-- TOC entry 4968 (class 2604 OID 17086)
-- Name: goscie id_goscia; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.goscie ALTER COLUMN id_goscia SET DEFAULT nextval('public.goscie_id_goscia_seq'::regclass);


--
-- TOC entry 4989 (class 2604 OID 17261)
-- Name: historia_rezerwacji id_historii; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historia_rezerwacji ALTER COLUMN id_historii SET DEFAULT nextval('public.historia_rezerwacji_id_historii_seq'::regclass);


--
-- TOC entry 4985 (class 2604 OID 17236)
-- Name: platnosci id_platnosci; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.platnosci ALTER COLUMN id_platnosci SET DEFAULT nextval('public.platnosci_id_platnosci_seq'::regclass);


--
-- TOC entry 4965 (class 2604 OID 17063)
-- Name: pokoje id_pokoju; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pokoje ALTER COLUMN id_pokoju SET DEFAULT nextval('public.pokoje_id_pokoju_seq'::regclass);


--
-- TOC entry 4971 (class 2604 OID 17108)
-- Name: pracownicy id_pracownika; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pracownicy ALTER COLUMN id_pracownika SET DEFAULT nextval('public.pracownicy_id_pracownika_seq'::regclass);


--
-- TOC entry 4975 (class 2604 OID 17131)
-- Name: rezerwacje id_rezerwacji; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje ALTER COLUMN id_rezerwacji SET DEFAULT nextval('public.rezerwacje_id_rezerwacji_seq'::regclass);


--
-- TOC entry 4983 (class 2604 OID 17211)
-- Name: rezerwacje_uslugi id_rez_uslugi; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje_uslugi ALTER COLUMN id_rez_uslugi SET DEFAULT nextval('public.rezerwacje_uslugi_id_rez_uslugi_seq'::regclass);


--
-- TOC entry 4979 (class 2604 OID 17166)
-- Name: szczegoly_rezerwacji id_szczegolu; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.szczegoly_rezerwacji ALTER COLUMN id_szczegolu SET DEFAULT nextval('public.szczegoly_rezerwacji_id_szczegolu_seq'::regclass);


--
-- TOC entry 4962 (class 2604 OID 17025)
-- Name: typy_pokoi id_typu; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.typy_pokoi ALTER COLUMN id_typu SET DEFAULT nextval('public.typy_pokoi_id_typu_seq'::regclass);


--
-- TOC entry 4980 (class 2604 OID 17192)
-- Name: uslugi_dodatkowe id_uslugi; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.uslugi_dodatkowe ALTER COLUMN id_uslugi SET DEFAULT nextval('public.uslugi_dodatkowe_id_uslugi_seq'::regclass);


--
-- TOC entry 5220 (class 0 OID 17039)
-- Dependencies: 222
-- Data for Name: cenniki_sezonowe; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.cenniki_sezonowe VALUES (1, 1, 'Sezon Letni 2026', '2026-07-01', '2026-08-31', 1.20);
INSERT INTO public.cenniki_sezonowe VALUES (2, 2, 'Sezon Letni 2026', '2026-07-01', '2026-08-31', 1.25);
INSERT INTO public.cenniki_sezonowe VALUES (3, 3, 'Sezon Letni 2026', '2026-07-01', '2026-08-31', 1.25);
INSERT INTO public.cenniki_sezonowe VALUES (4, 4, 'Sezon Letni 2026', '2026-07-01', '2026-08-31', 1.30);
INSERT INTO public.cenniki_sezonowe VALUES (5, 5, 'Sezon Letni 2026', '2026-07-01', '2026-08-31', 1.30);
INSERT INTO public.cenniki_sezonowe VALUES (6, 1, 'Jesien Promo 2026', '2026-10-15', '2026-11-30', 0.90);
INSERT INTO public.cenniki_sezonowe VALUES (7, 2, 'Jesien Promo 2026', '2026-10-15', '2026-11-30', 0.90);
INSERT INTO public.cenniki_sezonowe VALUES (8, 2, 'Swieta i Sylwester', '2026-12-23', '2027-01-03', 1.40);
INSERT INTO public.cenniki_sezonowe VALUES (9, 3, 'Swieta i Sylwester', '2026-12-23', '2027-01-03', 1.40);
INSERT INTO public.cenniki_sezonowe VALUES (10, 4, 'Swieta i Sylwester', '2026-12-23', '2027-01-03', 1.45);
INSERT INTO public.cenniki_sezonowe VALUES (11, 5, 'Swieta i Sylwester', '2026-12-23', '2027-01-03', 1.50);


--
-- TOC entry 5224 (class 0 OID 17083)
-- Dependencies: 226
-- Data for Name: goscie; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.goscie VALUES (1, 'Jan', 'Kowalski', 'jan.kowalski@example.pl', '+48 601 234 567', 'ABC123456', 10.00, '2024-05-12 10:15:00');
INSERT INTO public.goscie VALUES (2, 'Katarzyna', 'Wojcik', 'katarzyna.wojcik@example.pl', '+48 602 345 678', 'DEF234567', 5.00, '2025-01-20 14:30:00');
INSERT INTO public.goscie VALUES (3, 'Michal', 'Lewandowski', 'michal.lewandowski@example.pl', '+48 603 456 789', 'GHI345678', 15.00, '2023-11-04 09:00:00');
INSERT INTO public.goscie VALUES (4, 'Agnieszka', 'Mazur', 'agnieszka.mazur@example.pl', '+48 604 567 890', 'JKL456789', 0.00, '2026-08-20 18:45:00');
INSERT INTO public.goscie VALUES (5, 'Pawel', 'Krawczyk', 'pawel.krawczyk@example.pl', '+48 605 678 901', 'MNO567890', 0.00, '2026-12-01 11:20:00');
INSERT INTO public.goscie VALUES (6, 'Magdalena', 'Piotrowska', 'magdalena.piotrowska@example.pl', '+48 606 789 012', 'PQR678901', 5.00, '2025-06-15 16:10:00');
INSERT INTO public.goscie VALUES (7, 'Krzysztof', 'Grabowski', 'krzysztof.grabowski@example.pl', '+48 607 890 123', 'STU789012', 0.00, '2026-12-10 08:50:00');
INSERT INTO public.goscie VALUES (8, 'Natalia', 'Zajac', 'natalia.zajac@example.pl', '+48 608 901 234', 'VWX890123', 10.00, '2024-09-02 12:05:00');
INSERT INTO public.goscie VALUES (9, 'Lukasz', 'Krol', 'lukasz.krol@example.pl', '+48 609 012 345', 'YZA901234', 0.00, '2026-11-28 20:15:00');
INSERT INTO public.goscie VALUES (10, 'Joanna', 'Wieczorek', 'joanna.wieczorek@example.pl', '+48 610 123 456', 'BCD012345', 0.00, '2026-12-16 13:40:00');
INSERT INTO public.goscie VALUES (11, 'Adam', 'Wrobel', 'adam.wrobel@example.pl', '+48 611 234 567', 'EFG112233', 0.00, '2026-11-05 17:00:00');
INSERT INTO public.goscie VALUES (12, 'Zofia', 'Stepien', 'zofia.stepien@example.pl', '+48 612 345 678', 'HIJ223344', 5.00, '2025-03-19 10:30:00');


--
-- TOC entry 5238 (class 0 OID 17258)
-- Dependencies: 240
-- Data for Name: historia_rezerwacji; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.historia_rezerwacji VALUES (1, 1, 1, NULL, 'oczekujaca', '2026-06-15 11:20:00', 'Utworzenie rezerwacji w recepcji');
INSERT INTO public.historia_rezerwacji VALUES (2, 1, 1, 'oczekujaca', 'potwierdzona', '2026-06-16 09:15:00', 'Zaksiegowano zaliczke');
INSERT INTO public.historia_rezerwacji VALUES (3, 1, 2, 'potwierdzona', 'zameldowana', '2026-07-10 15:10:00', 'Check-in goscia');
INSERT INTO public.historia_rezerwacji VALUES (4, 1, 1, 'zameldowana', 'wymeldowana', '2026-07-14 10:45:00', 'Check-out i pelne rozliczenie pobytu');
INSERT INTO public.historia_rezerwacji VALUES (5, 2, 4, NULL, 'potwierdzona', '2026-07-02 09:40:00', 'Rezerwacja VIP zatwierdzona przez managera');
INSERT INTO public.historia_rezerwacji VALUES (6, 2, 1, 'potwierdzona', 'zameldowana', '2026-08-01 14:30:00', 'Check-in goscia VIP');
INSERT INTO public.historia_rezerwacji VALUES (7, 2, 3, 'zameldowana', 'wymeldowana', '2026-08-05 11:20:00', 'Check-out zakonczony');
INSERT INTO public.historia_rezerwacji VALUES (8, 3, NULL, NULL, 'oczekujaca', '2026-08-21 19:05:00', 'Rezerwacja online przez goscia');
INSERT INTO public.historia_rezerwacji VALUES (9, 3, NULL, 'oczekujaca', 'potwierdzona', '2026-08-21 19:10:00', 'Automatyczne potwierdzenie po platnosci BLIK');
INSERT INTO public.historia_rezerwacji VALUES (10, 3, 2, 'potwierdzona', 'anulowana', '2026-09-01 10:00:00', 'Rezygnacja goscia, zlecono zwrot zaliczki');
INSERT INTO public.historia_rezerwacji VALUES (11, 4, 2, NULL, 'potwierdzona', '2026-10-05 13:15:00', 'Rezerwacja telefoniczna');
INSERT INTO public.historia_rezerwacji VALUES (12, 4, 2, 'potwierdzona', 'zameldowana', '2026-10-20 16:00:00', 'Check-in');
INSERT INTO public.historia_rezerwacji VALUES (13, 4, 3, 'zameldowana', 'wymeldowana', '2026-10-23 09:50:00', 'Check-out i wystawienie faktury');
INSERT INTO public.historia_rezerwacji VALUES (14, 5, 1, NULL, 'potwierdzona', '2026-10-25 10:00:00', 'Rezerwacja firmowa (2 pokoje)');
INSERT INTO public.historia_rezerwacji VALUES (15, 5, 1, 'potwierdzona', 'zameldowana', '2026-11-10 15:00:00', 'Check-in grupy');
INSERT INTO public.historia_rezerwacji VALUES (16, 5, 2, 'zameldowana', 'wymeldowana', '2026-11-13 11:00:00', 'Check-out grupy');
INSERT INTO public.historia_rezerwacji VALUES (17, 6, 3, NULL, 'potwierdzona', '2026-12-05 14:10:00', 'Rezerwacja bez zaliczki');
INSERT INTO public.historia_rezerwacji VALUES (18, 6, 1, 'potwierdzona', 'zameldowana', '2026-12-18 15:20:00', 'Check-in');
INSERT INTO public.historia_rezerwacji VALUES (19, 6, 3, 'zameldowana', 'wymeldowana', '2026-12-20 10:15:00', 'Check-out, pokoj przekazany do sprzatania');
INSERT INTO public.historia_rezerwacji VALUES (20, 7, 1, NULL, 'oczekujaca', '2026-11-18 16:30:00', 'Utworzenie rezerwacji rodzinnej');
INSERT INTO public.historia_rezerwacji VALUES (21, 7, 1, 'oczekujaca', 'potwierdzona', '2026-11-20 14:05:00', 'Wplynela zaliczka');
INSERT INTO public.historia_rezerwacji VALUES (22, 7, 1, 'potwierdzona', 'zameldowana', '2026-12-18 14:40:00', 'Check-in rodziny (pokoje 103 i 301)');
INSERT INTO public.historia_rezerwacji VALUES (23, 8, 2, NULL, 'potwierdzona', '2026-12-10 09:12:00', 'Rezerwacja potwierdzona zaliczka BLIK');
INSERT INTO public.historia_rezerwacji VALUES (24, 8, 2, 'potwierdzona', 'zameldowana', '2026-12-19 17:05:00', 'Check-in goscia');
INSERT INTO public.historia_rezerwacji VALUES (25, 9, 4, NULL, 'oczekujaca', '2026-10-12 12:00:00', 'Wstepna rezerwacja sylwestrowa');
INSERT INTO public.historia_rezerwacji VALUES (26, 9, 4, 'oczekujaca', 'potwierdzona', '2026-10-13 15:25:00', 'Zaksiegowano zaliczke sylwestrowa');
INSERT INTO public.historia_rezerwacji VALUES (27, 10, NULL, NULL, 'potwierdzona', '2026-11-28 20:35:00', 'Rezerwacja online potwierdzona BLIK');
INSERT INTO public.historia_rezerwacji VALUES (28, 11, NULL, NULL, 'oczekujaca', '2026-12-16 13:55:00', 'Rezerwacja online - brak zaksiegowanej wplaty');
INSERT INTO public.historia_rezerwacji VALUES (29, 12, 3, NULL, 'oczekujaca', '2026-12-19 11:10:00', 'Rezerwacja wstepna na ferie');
INSERT INTO public.historia_rezerwacji VALUES (30, 13, 2, NULL, 'oczekujaca', '2026-11-05 17:15:00', 'Utworzenie rezerwacji');
INSERT INTO public.historia_rezerwacji VALUES (31, 13, 2, 'oczekujaca', 'anulowana', '2026-11-06 08:00:00', 'Odrzucona transakcja kartowa - anulacja');


--
-- TOC entry 5236 (class 0 OID 17233)
-- Dependencies: 238
-- Data for Name: platnosci; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.platnosci VALUES (1, 1, 800.00, '2026-06-16 09:12:00', 'przelew', 'oplacona', true, 'TRX-2026-0001A');
INSERT INTO public.platnosci VALUES (2, 1, 2080.00, '2026-07-14 10:40:00', 'karta', 'oplacona', false, 'TRX-2026-0001B');
INSERT INTO public.platnosci VALUES (3, 2, 5762.00, '2026-08-05 11:15:00', 'karta', 'oplacona', false, 'TRX-2026-0002');
INSERT INTO public.platnosci VALUES (4, 3, 200.00, '2026-08-21 19:10:00', 'blik', 'zwrocona', true, 'TRX-2026-0003');
INSERT INTO public.platnosci VALUES (5, 4, 759.30, '2026-10-23 09:45:00', 'karta', 'oplacona', false, 'TRX-2026-0004');
INSERT INTO public.platnosci VALUES (6, 5, 2171.40, '2026-11-13 10:50:00', 'przelew', 'oplacona', false, 'TRX-2026-0005');
INSERT INTO public.platnosci VALUES (7, 6, 940.00, '2026-12-20 10:10:00', 'gotowka', 'oplacona', false, 'TRX-2026-0006');
INSERT INTO public.platnosci VALUES (8, 7, 1000.00, '2026-11-20 14:00:00', 'przelew', 'oplacona', true, 'TRX-2026-0007A');
INSERT INTO public.platnosci VALUES (9, 8, 400.00, '2026-12-10 09:12:00', 'blik', 'oplacona', true, 'TRX-2026-0008A');
INSERT INTO public.platnosci VALUES (10, 9, 2000.00, '2026-10-13 15:20:00', 'karta', 'oplacona', true, 'TRX-2026-0009A');
INSERT INTO public.platnosci VALUES (11, 10, 800.00, '2026-11-28 20:35:00', 'blik', 'oplacona', true, 'TRX-2026-0010A');
INSERT INTO public.platnosci VALUES (12, 11, 300.00, '2026-12-16 14:00:00', 'przelew', 'oczekujaca', true, 'TRX-2026-0011A');
INSERT INTO public.platnosci VALUES (13, 13, 396.00, '2026-11-05 17:18:00', 'karta', 'nieudana', false, 'TRX-2026-0013');


--
-- TOC entry 5222 (class 0 OID 17060)
-- Dependencies: 224
-- Data for Name: pokoje; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.pokoje VALUES (1, '101', 1, 1, 'dostepny', false);
INSERT INTO public.pokoje VALUES (2, '102', 1, 1, 'dostepny', false);
INSERT INTO public.pokoje VALUES (3, '103', 1, 2, 'zajety', false);
INSERT INTO public.pokoje VALUES (4, '104', 1, 2, 'sprzatanie', true);
INSERT INTO public.pokoje VALUES (5, '105', 1, 2, 'dostepny', true);
INSERT INTO public.pokoje VALUES (6, '201', 2, 2, 'dostepny', true);
INSERT INTO public.pokoje VALUES (7, '202', 2, 3, 'zajety', true);
INSERT INTO public.pokoje VALUES (8, '203', 2, 3, 'dostepny', true);
INSERT INTO public.pokoje VALUES (9, '204', 2, 3, 'awaria', true);
INSERT INTO public.pokoje VALUES (10, '205', 2, 4, 'dostepny', true);
INSERT INTO public.pokoje VALUES (11, '301', 3, 4, 'zajety', true);
INSERT INTO public.pokoje VALUES (12, '302', 3, 4, 'dostepny', true);
INSERT INTO public.pokoje VALUES (13, '303', 3, 5, 'dostepny', true);
INSERT INTO public.pokoje VALUES (14, '304', 3, 5, 'dostepny', true);
INSERT INTO public.pokoje VALUES (15, '001', 0, 1, 'dostepny', false);


--
-- TOC entry 5226 (class 0 OID 17105)
-- Dependencies: 228
-- Data for Name: pracownicy; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.pracownicy VALUES (1, 'Anna', 'Kowalczyk', 'anna.kowalczyk@hotelgrand.pl', 'akowalczyk', 'recepcjonista', true, '2023-03-01');
INSERT INTO public.pracownicy VALUES (2, 'Marek', 'Zielinski', 'marek.zielinski@hotelgrand.pl', 'mzielinski', 'recepcjonista', true, '2024-01-15');
INSERT INTO public.pracownicy VALUES (3, 'Karolina', 'Nowak', 'karolina.nowak@hotelgrand.pl', 'knowak', 'recepcjonista', true, '2025-05-01');
INSERT INTO public.pracownicy VALUES (4, 'Tomasz', 'Wisniewski', 'tomasz.wisniewski@hotelgrand.pl', 'twisniewski', 'manager', true, '2021-09-01');
INSERT INTO public.pracownicy VALUES (5, 'Piotr', 'Kaminski', 'piotr.kaminski@hotelgrand.pl', 'pkaminski', 'admin', true, '2022-02-10');
INSERT INTO public.pracownicy VALUES (6, 'Ewa', 'Dabrowska', 'ewa.dabrowska@hotelgrand.pl', 'edabrowska', 'obsluga', false, '2023-06-01');


--
-- TOC entry 5228 (class 0 OID 17128)
-- Dependencies: 230
-- Data for Name: rezerwacje; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.rezerwacje VALUES (1, 'RES-2026-0001', 1, 1, '2026-06-15 11:20:00', '2026-07-10', '2026-07-14', '2026-07-10 15:10:00', '2026-07-14 10:45:00', 'wymeldowana', 10.00, 'Prosba o pokoj od strony parku.');
INSERT INTO public.rezerwacje VALUES (2, 'RES-2026-0002', 3, 4, '2026-07-02 09:40:00', '2026-08-01', '2026-08-05', '2026-08-01 14:30:00', '2026-08-05 11:20:00', 'wymeldowana', 15.00, 'Gosc VIP - wino powitalne w pokoju.');
INSERT INTO public.rezerwacje VALUES (3, 'RES-2026-0003', 4, NULL, '2026-08-21 19:05:00', '2026-09-12', '2026-09-14', NULL, NULL, 'anulowana', 0.00, 'Anulacja z powodu zmiany planow podrozy.');
INSERT INTO public.rezerwacje VALUES (4, 'RES-2026-0004', 2, 2, '2026-10-05 13:15:00', '2026-10-20', '2026-10-23', '2026-10-20 16:00:00', '2026-10-23 09:50:00', 'wymeldowana', 5.00, 'Faktura VAT na firme.');
INSERT INTO public.rezerwacje VALUES (5, 'RES-2026-0005', 6, 1, '2026-10-25 10:00:00', '2026-11-10', '2026-11-13', '2026-11-10 15:00:00', '2026-11-13 11:00:00', 'wymeldowana', 5.00, 'Rezerwacja grupowa na konferencje.');
INSERT INTO public.rezerwacje VALUES (6, 'RES-2026-0006', 5, 3, '2026-12-05 14:10:00', '2026-12-18', '2026-12-20', '2026-12-18 15:20:00', '2026-12-20 10:15:00', 'wymeldowana', 0.00, NULL);
INSERT INTO public.rezerwacje VALUES (7, 'RES-2026-0007', 8, 1, '2026-11-18 16:30:00', '2026-12-18', '2026-12-22', '2026-12-18 14:40:00', NULL, 'zameldowana', 10.00, 'Rodzina z malym dzieckiem - potrzebne lozeczko w pokoju 301.');
INSERT INTO public.rezerwacje VALUES (8, 'RES-2026-0008', 7, 2, '2026-12-10 09:05:00', '2026-12-19', '2026-12-21', '2026-12-19 17:05:00', NULL, 'zameldowana', 0.00, 'Prosba o pozny check-out w dniu wyjazdu.');
INSERT INTO public.rezerwacje VALUES (9, 'RES-2026-0009', 3, 4, '2026-10-12 12:00:00', '2026-12-29', '2027-01-02', NULL, NULL, 'potwierdzona', 15.00, 'Pobyt sylwestrowy, rezerwacja stolika na bal.');
INSERT INTO public.rezerwacje VALUES (10, 'RES-2026-0010', 9, NULL, '2026-11-28 20:30:00', '2026-12-30', '2027-01-02', NULL, NULL, 'potwierdzona', 0.00, 'Przyjazd z malym psem (corgi).');
INSERT INTO public.rezerwacje VALUES (11, 'RES-2026-0011', 10, NULL, '2026-12-16 13:55:00', '2027-01-15', '2027-01-18', NULL, NULL, 'oczekujaca', 0.00, 'Oczekiwanie na zaksiegowanie przelewu.');
INSERT INTO public.rezerwacje VALUES (12, 'RES-2026-0012', 12, 3, '2026-12-19 11:10:00', '2027-01-20', '2027-01-24', NULL, NULL, 'oczekujaca', 5.00, 'Rezerwacja wstepna na ferie zimowe.');
INSERT INTO public.rezerwacje VALUES (13, 'RES-2026-0013', 11, 2, '2026-11-05 17:15:00', '2026-11-22', '2026-11-24', NULL, NULL, 'anulowana', 0.00, 'Anulowana automatycznie po odrzuceniu platnosci.');


--
-- TOC entry 5234 (class 0 OID 17208)
-- Dependencies: 236
-- Data for Name: rezerwacje_uslugi; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.rezerwacje_uslugi VALUES (1, 1, 1, 8, 65.00, '2026-07-11');
INSERT INTO public.rezerwacje_uslugi VALUES (2, 1, 2, 4, 50.00, '2026-07-10');
INSERT INTO public.rezerwacje_uslugi VALUES (3, 2, 3, 2, 120.00, '2026-08-02');
INSERT INTO public.rezerwacje_uslugi VALUES (4, 2, 4, 2, 240.00, '2026-08-03');
INSERT INTO public.rezerwacje_uslugi VALUES (5, 2, 5, 1, 180.00, '2026-08-01');
INSERT INTO public.rezerwacje_uslugi VALUES (6, 4, 1, 3, 65.00, '2026-10-21');
INSERT INTO public.rezerwacje_uslugi VALUES (7, 5, 1, 9, 65.00, '2026-11-11');
INSERT INTO public.rezerwacje_uslugi VALUES (8, 5, 2, 3, 50.00, '2026-11-10');
INSERT INTO public.rezerwacje_uslugi VALUES (9, 6, 1, 4, 65.00, '2026-12-19');
INSERT INTO public.rezerwacje_uslugi VALUES (10, 7, 1, 24, 65.00, '2026-12-19');
INSERT INTO public.rezerwacje_uslugi VALUES (11, 7, 6, 4, 30.00, '2026-12-18');
INSERT INTO public.rezerwacje_uslugi VALUES (12, 7, 2, 4, 50.00, '2026-12-18');
INSERT INTO public.rezerwacje_uslugi VALUES (13, 8, 3, 2, 120.00, '2026-12-20');
INSERT INTO public.rezerwacje_uslugi VALUES (14, 8, 8, 1, 150.00, '2026-12-21');
INSERT INTO public.rezerwacje_uslugi VALUES (15, 9, 3, 4, 120.00, '2026-12-30');
INSERT INTO public.rezerwacje_uslugi VALUES (16, 9, 5, 2, 180.00, '2026-12-29');
INSERT INTO public.rezerwacje_uslugi VALUES (17, 10, 7, 3, 80.00, '2026-12-30');
INSERT INTO public.rezerwacje_uslugi VALUES (18, 10, 2, 3, 50.00, '2026-12-30');


--
-- TOC entry 5230 (class 0 OID 17163)
-- Dependencies: 232
-- Data for Name: szczegoly_rezerwacji; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.szczegoly_rezerwacji VALUES (1, 1, 8, 2, 600.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (2, 2, 13, 2, 1430.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (3, 3, 5, 2, 340.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (4, 4, 1, 1, 198.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (5, 5, 2, 1, 198.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (6, 5, 6, 2, 306.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (7, 6, 4, 2, 340.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (8, 7, 3, 2, 340.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (9, 7, 11, 4, 620.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (10, 8, 7, 2, 480.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (11, 9, 14, 4, 1650.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (12, 10, 10, 3, 899.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (13, 11, 5, 2, 340.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (14, 12, 12, 4, 620.00);
INSERT INTO public.szczegoly_rezerwacji VALUES (15, 13, 15, 1, 198.00);


--
-- TOC entry 5218 (class 0 OID 17022)
-- Dependencies: 220
-- Data for Name: typy_pokoi; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.typy_pokoi VALUES (1, 'Jednoosobowy Standard', 'Kompaktowy pokoj dla 1 osoby z biurkiem do pracy i szybkim Wi-Fi.', 1, 220.00);
INSERT INTO public.typy_pokoi VALUES (2, 'Dwuosobowy Standard', 'Komfortowy pokoj z lozkiem malzenskim lub dwoma pojedynczymi.', 2, 340.00);
INSERT INTO public.typy_pokoi VALUES (3, 'Dwuosobowy Deluxe', 'Przestronny pokoj o podwyzszonym standardzie z ekspresem do kawy i widokiem na park.', 2, 480.00);
INSERT INTO public.typy_pokoi VALUES (4, 'Rodzinny Studio', 'Dwupokojowe studio dla rodzin z dziecmi (sypialnia + czesc dzienna).', 4, 620.00);
INSERT INTO public.typy_pokoi VALUES (5, 'Apartament Prezydencki', 'Luksusowy apartament na ostatnim pietrze z tarasem, jacuzzi i salonem.', 4, 1100.00);


--
-- TOC entry 5232 (class 0 OID 17189)
-- Dependencies: 234
-- Data for Name: uslugi_dodatkowe; Type: TABLE DATA; Schema: public; Owner: postgres
--

INSERT INTO public.uslugi_dodatkowe VALUES (1, 'Sniadanie bufetowe', 'Bogaty bufet sniadaniowy serwowany w godz. 7:00-10:30.', 65.00, 'osoba/doba', true);
INSERT INTO public.uslugi_dodatkowe VALUES (2, 'Parking podziemny', 'Monitorowane miejsce postojowe w garazu podziemnym.', 50.00, 'doba', true);
INSERT INTO public.uslugi_dodatkowe VALUES (3, 'Wejscie do strefy SPA', 'Nielimitowany dostep do saun, basenu i jacuzzi w dniu wizyty.', 120.00, 'osoba', true);
INSERT INTO public.uslugi_dodatkowe VALUES (4, 'Masaz relaksacyjny (60 min)', 'Pelny masaz calego ciala olejkami aromatycznymi.', 240.00, 'zabieg', true);
INSERT INTO public.uslugi_dodatkowe VALUES (5, 'Transfer z lotniska', 'Prywatny odbior samochodem klasy biznes z lotniska.', 180.00, 'kurs', true);
INSERT INTO public.uslugi_dodatkowe VALUES (6, 'Lozeczko dzieciece', 'Dostawka lozeczka turystycznego z posciela dla niemowlat.', 30.00, 'doba', true);
INSERT INTO public.uslugi_dodatkowe VALUES (7, 'Pobyt ze zwierzeciem', 'Oplata za pobyt psa lub kota wraz z miskami powitalnymi.', 80.00, 'doba', true);
INSERT INTO public.uslugi_dodatkowe VALUES (8, 'Pozny check-out (do 15:00)', 'Przedluzenie doby hotelowej o 4 godziny.', 150.00, 'usluga', true);


--
-- TOC entry 5255 (class 0 OID 0)
-- Dependencies: 221
-- Name: cenniki_sezonowe_id_cennika_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.cenniki_sezonowe_id_cennika_seq', 11, true);


--
-- TOC entry 5256 (class 0 OID 0)
-- Dependencies: 225
-- Name: goscie_id_goscia_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.goscie_id_goscia_seq', 12, true);


--
-- TOC entry 5257 (class 0 OID 0)
-- Dependencies: 239
-- Name: historia_rezerwacji_id_historii_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.historia_rezerwacji_id_historii_seq', 31, true);


--
-- TOC entry 5258 (class 0 OID 0)
-- Dependencies: 237
-- Name: platnosci_id_platnosci_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.platnosci_id_platnosci_seq', 13, true);


--
-- TOC entry 5259 (class 0 OID 0)
-- Dependencies: 223
-- Name: pokoje_id_pokoju_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.pokoje_id_pokoju_seq', 15, true);


--
-- TOC entry 5260 (class 0 OID 0)
-- Dependencies: 227
-- Name: pracownicy_id_pracownika_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.pracownicy_id_pracownika_seq', 6, true);


--
-- TOC entry 5261 (class 0 OID 0)
-- Dependencies: 229
-- Name: rezerwacje_id_rezerwacji_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.rezerwacje_id_rezerwacji_seq', 13, true);


--
-- TOC entry 5262 (class 0 OID 0)
-- Dependencies: 235
-- Name: rezerwacje_uslugi_id_rez_uslugi_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.rezerwacje_uslugi_id_rez_uslugi_seq', 18, true);


--
-- TOC entry 5263 (class 0 OID 0)
-- Dependencies: 231
-- Name: szczegoly_rezerwacji_id_szczegolu_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.szczegoly_rezerwacji_id_szczegolu_seq', 15, true);


--
-- TOC entry 5264 (class 0 OID 0)
-- Dependencies: 219
-- Name: typy_pokoi_id_typu_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.typy_pokoi_id_typu_seq', 5, true);


--
-- TOC entry 5265 (class 0 OID 0)
-- Dependencies: 233
-- Name: uslugi_dodatkowe_id_uslugi_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.uslugi_dodatkowe_id_uslugi_seq', 8, true);


--
-- TOC entry 5013 (class 2606 OID 17053)
-- Name: cenniki_sezonowe cenniki_sezonowe_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cenniki_sezonowe
    ADD CONSTRAINT cenniki_sezonowe_pkey PRIMARY KEY (id_cennika);


--
-- TOC entry 5021 (class 2606 OID 17101)
-- Name: goscie goscie_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.goscie
    ADD CONSTRAINT goscie_email_key UNIQUE (email);


--
-- TOC entry 5023 (class 2606 OID 17103)
-- Name: goscie goscie_nr_dokumentu_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.goscie
    ADD CONSTRAINT goscie_nr_dokumentu_key UNIQUE (nr_dokumentu);


--
-- TOC entry 5025 (class 2606 OID 17099)
-- Name: goscie goscie_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.goscie
    ADD CONSTRAINT goscie_pkey PRIMARY KEY (id_goscia);


--
-- TOC entry 5057 (class 2606 OID 17270)
-- Name: historia_rezerwacji historia_rezerwacji_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historia_rezerwacji
    ADD CONSTRAINT historia_rezerwacji_pkey PRIMARY KEY (id_historii);


--
-- TOC entry 5053 (class 2606 OID 17251)
-- Name: platnosci platnosci_nr_transakcji_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.platnosci
    ADD CONSTRAINT platnosci_nr_transakcji_key UNIQUE (nr_transakcji);


--
-- TOC entry 5055 (class 2606 OID 17249)
-- Name: platnosci platnosci_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.platnosci
    ADD CONSTRAINT platnosci_pkey PRIMARY KEY (id_platnosci);


--
-- TOC entry 5017 (class 2606 OID 17076)
-- Name: pokoje pokoje_numer_pokoju_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pokoje
    ADD CONSTRAINT pokoje_numer_pokoju_key UNIQUE (numer_pokoju);


--
-- TOC entry 5019 (class 2606 OID 17074)
-- Name: pokoje pokoje_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pokoje
    ADD CONSTRAINT pokoje_pkey PRIMARY KEY (id_pokoju);


--
-- TOC entry 5027 (class 2606 OID 17124)
-- Name: pracownicy pracownicy_email_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pracownicy
    ADD CONSTRAINT pracownicy_email_key UNIQUE (email);


--
-- TOC entry 5029 (class 2606 OID 17126)
-- Name: pracownicy pracownicy_login_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pracownicy
    ADD CONSTRAINT pracownicy_login_key UNIQUE (login);


--
-- TOC entry 5031 (class 2606 OID 17122)
-- Name: pracownicy pracownicy_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pracownicy
    ADD CONSTRAINT pracownicy_pkey PRIMARY KEY (id_pracownika);


--
-- TOC entry 5036 (class 2606 OID 17151)
-- Name: rezerwacje rezerwacje_kod_rezerwacji_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje
    ADD CONSTRAINT rezerwacje_kod_rezerwacji_key UNIQUE (kod_rezerwacji);


--
-- TOC entry 5038 (class 2606 OID 17149)
-- Name: rezerwacje rezerwacje_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje
    ADD CONSTRAINT rezerwacje_pkey PRIMARY KEY (id_rezerwacji);


--
-- TOC entry 5050 (class 2606 OID 17221)
-- Name: rezerwacje_uslugi rezerwacje_uslugi_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje_uslugi
    ADD CONSTRAINT rezerwacje_uslugi_pkey PRIMARY KEY (id_rez_uslugi);


--
-- TOC entry 5042 (class 2606 OID 17175)
-- Name: szczegoly_rezerwacji szczegoly_rezerwacji_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.szczegoly_rezerwacji
    ADD CONSTRAINT szczegoly_rezerwacji_pkey PRIMARY KEY (id_szczegolu);


--
-- TOC entry 5009 (class 2606 OID 17037)
-- Name: typy_pokoi typy_pokoi_nazwa_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.typy_pokoi
    ADD CONSTRAINT typy_pokoi_nazwa_key UNIQUE (nazwa);


--
-- TOC entry 5011 (class 2606 OID 17035)
-- Name: typy_pokoi typy_pokoi_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.typy_pokoi
    ADD CONSTRAINT typy_pokoi_pkey PRIMARY KEY (id_typu);


--
-- TOC entry 5044 (class 2606 OID 17177)
-- Name: szczegoly_rezerwacji uq_rezerwacja_pokoj; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.szczegoly_rezerwacji
    ADD CONSTRAINT uq_rezerwacja_pokoj UNIQUE (id_rezerwacji, id_pokoju);


--
-- TOC entry 5046 (class 2606 OID 17206)
-- Name: uslugi_dodatkowe uslugi_dodatkowe_nazwa_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.uslugi_dodatkowe
    ADD CONSTRAINT uslugi_dodatkowe_nazwa_key UNIQUE (nazwa);


--
-- TOC entry 5048 (class 2606 OID 17204)
-- Name: uslugi_dodatkowe uslugi_dodatkowe_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.uslugi_dodatkowe
    ADD CONSTRAINT uslugi_dodatkowe_pkey PRIMARY KEY (id_uslugi);


--
-- TOC entry 5014 (class 1259 OID 17282)
-- Name: idx_cenniki_typu_daty; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_cenniki_typu_daty ON public.cenniki_sezonowe USING btree (id_typu, data_od, data_do);


--
-- TOC entry 5058 (class 1259 OID 17289)
-- Name: idx_historia_rezerwacja; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_historia_rezerwacja ON public.historia_rezerwacji USING btree (id_rezerwacji);


--
-- TOC entry 5051 (class 1259 OID 17288)
-- Name: idx_platnosci_rezerwacja; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_platnosci_rezerwacja ON public.platnosci USING btree (id_rezerwacji);


--
-- TOC entry 5015 (class 1259 OID 17281)
-- Name: idx_pokoje_id_typu; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_pokoje_id_typu ON public.pokoje USING btree (id_typu);


--
-- TOC entry 5032 (class 1259 OID 17284)
-- Name: idx_rezerwacje_daty; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_rezerwacje_daty ON public.rezerwacje USING btree (data_zameldowania_plan, data_wymeldowania_plan);


--
-- TOC entry 5033 (class 1259 OID 17283)
-- Name: idx_rezerwacje_gosc; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_rezerwacje_gosc ON public.rezerwacje USING btree (id_goscia);


--
-- TOC entry 5034 (class 1259 OID 17285)
-- Name: idx_rezerwacje_status; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_rezerwacje_status ON public.rezerwacje USING btree (status);


--
-- TOC entry 5039 (class 1259 OID 17286)
-- Name: idx_szczegoly_pokoj; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_szczegoly_pokoj ON public.szczegoly_rezerwacji USING btree (id_pokoju);


--
-- TOC entry 5040 (class 1259 OID 17287)
-- Name: idx_szczegoly_rezerwacja; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_szczegoly_rezerwacja ON public.szczegoly_rezerwacji USING btree (id_rezerwacji);


--
-- TOC entry 5059 (class 2606 OID 17054)
-- Name: cenniki_sezonowe cenniki_sezonowe_id_typu_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.cenniki_sezonowe
    ADD CONSTRAINT cenniki_sezonowe_id_typu_fkey FOREIGN KEY (id_typu) REFERENCES public.typy_pokoi(id_typu) ON DELETE CASCADE;


--
-- TOC entry 5068 (class 2606 OID 17276)
-- Name: historia_rezerwacji historia_rezerwacji_id_pracownika_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historia_rezerwacji
    ADD CONSTRAINT historia_rezerwacji_id_pracownika_fkey FOREIGN KEY (id_pracownika) REFERENCES public.pracownicy(id_pracownika) ON DELETE SET NULL;


--
-- TOC entry 5069 (class 2606 OID 17271)
-- Name: historia_rezerwacji historia_rezerwacji_id_rezerwacji_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.historia_rezerwacji
    ADD CONSTRAINT historia_rezerwacji_id_rezerwacji_fkey FOREIGN KEY (id_rezerwacji) REFERENCES public.rezerwacje(id_rezerwacji) ON DELETE CASCADE;


--
-- TOC entry 5067 (class 2606 OID 17252)
-- Name: platnosci platnosci_id_rezerwacji_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.platnosci
    ADD CONSTRAINT platnosci_id_rezerwacji_fkey FOREIGN KEY (id_rezerwacji) REFERENCES public.rezerwacje(id_rezerwacji) ON DELETE RESTRICT;


--
-- TOC entry 5060 (class 2606 OID 17077)
-- Name: pokoje pokoje_id_typu_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.pokoje
    ADD CONSTRAINT pokoje_id_typu_fkey FOREIGN KEY (id_typu) REFERENCES public.typy_pokoi(id_typu) ON DELETE RESTRICT;


--
-- TOC entry 5061 (class 2606 OID 17152)
-- Name: rezerwacje rezerwacje_id_goscia_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje
    ADD CONSTRAINT rezerwacje_id_goscia_fkey FOREIGN KEY (id_goscia) REFERENCES public.goscie(id_goscia) ON DELETE RESTRICT;


--
-- TOC entry 5062 (class 2606 OID 17157)
-- Name: rezerwacje rezerwacje_id_pracownika_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje
    ADD CONSTRAINT rezerwacje_id_pracownika_fkey FOREIGN KEY (id_pracownika) REFERENCES public.pracownicy(id_pracownika) ON DELETE SET NULL;


--
-- TOC entry 5065 (class 2606 OID 17222)
-- Name: rezerwacje_uslugi rezerwacje_uslugi_id_rezerwacji_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje_uslugi
    ADD CONSTRAINT rezerwacje_uslugi_id_rezerwacji_fkey FOREIGN KEY (id_rezerwacji) REFERENCES public.rezerwacje(id_rezerwacji) ON DELETE CASCADE;


--
-- TOC entry 5066 (class 2606 OID 17227)
-- Name: rezerwacje_uslugi rezerwacje_uslugi_id_uslugi_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.rezerwacje_uslugi
    ADD CONSTRAINT rezerwacje_uslugi_id_uslugi_fkey FOREIGN KEY (id_uslugi) REFERENCES public.uslugi_dodatkowe(id_uslugi) ON DELETE RESTRICT;


--
-- TOC entry 5063 (class 2606 OID 17183)
-- Name: szczegoly_rezerwacji szczegoly_rezerwacji_id_pokoju_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.szczegoly_rezerwacji
    ADD CONSTRAINT szczegoly_rezerwacji_id_pokoju_fkey FOREIGN KEY (id_pokoju) REFERENCES public.pokoje(id_pokoju) ON DELETE RESTRICT;


--
-- TOC entry 5064 (class 2606 OID 17178)
-- Name: szczegoly_rezerwacji szczegoly_rezerwacji_id_rezerwacji_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.szczegoly_rezerwacji
    ADD CONSTRAINT szczegoly_rezerwacji_id_rezerwacji_fkey FOREIGN KEY (id_rezerwacji) REFERENCES public.rezerwacje(id_rezerwacji) ON DELETE CASCADE;


-- Completed on 2026-12-20 19:46:28

--
-- PostgreSQL database dump complete
--

\unrestrict WeDmrQEapado2qrKO2BTA3bFKlY9JgQh8qjB6dfMY0dajuuBlBe1DyZ6ftPGpRo

