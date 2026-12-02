/*******************************************************************************
   Chinook Database 1.4.5 - SCHEMA (DDL) script for Oracle 12c and later
   ---------------------------------------------------------------------------
   Creates:  the CHINOOK schema (user), 11 tables, primary keys, foreign keys,
             check constraints, FK indexes, and table/column comments
             (descriptions you can read in USER_TAB_COMMENTS and
             USER_COL_COMMENTS, or on the "Comments" tab in SQL Developer).

   Data:     load it afterwards with  chinook_data.sql

   Source:   Chinook sample database by Luis Rocha
             https://github.com/lerocha/chinook-database (MIT licence)

   How to run (SQL*Plus, SQLcl or SQL Developer "Run Script" / F5):
     Option A - let the script create the schema (recommended)
       1. Connect as SYSTEM (or another DBA) to the PLUGGABLE database,
          not to CDB$ROOT:   sqlplus system/<pwd>@//host:1521/<PDB_SERVICE>
       2. Edit the DEFINE values below if you want another name/password.
       3. @chinook_schema.sql
     Option B - you already have a schema/user
       1. Connect as that user.
       2. Set schema_name below to that user name (UPPER CASE).
       3. @chinook_schema.sql      (user creation is skipped automatically)

   Re-runnable: if the schema already exists, its 11 Chinook tables are dropped
   and recreated. Nothing else in the schema is touched.
********************************************************************************/

SET DEFINE ON
SET VERIFY OFF
SET FEEDBACK OFF
SET SERVEROUTPUT ON
SET SQLBLANKLINES ON

-------------------------------------------------------------------------------
-- Settings - change here if needed
-------------------------------------------------------------------------------
DEFINE schema_name       = CHINOOK
DEFINE schema_password   = Chinook_2026
DEFINE schema_tablespace = USERS

WHENEVER SQLERROR EXIT SQL.SQLCODE

/*******************************************************************************
   1. Create the schema (user) if missing, otherwise drop old Chinook tables
********************************************************************************/
DECLARE
  l_count PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_count FROM all_users WHERE username = '&schema_name';

  IF l_count = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER &schema_name IDENTIFIED BY "&schema_password"'
                   || ' DEFAULT TABLESPACE &schema_tablespace'
                   || ' QUOTA UNLIMITED ON &schema_tablespace';
    EXECUTE IMMEDIATE 'GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW,'
                   || ' CREATE SEQUENCE, CREATE PROCEDURE TO &schema_name';
    DBMS_OUTPUT.PUT_LINE('Schema &schema_name created.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Schema &schema_name already exists - dropping old Chinook tables.');
    FOR t IN (SELECT table_name
                FROM all_tables
               WHERE owner = '&schema_name'
                 AND table_name IN ('PLAYLIST_TRACK', 'INVOICE_LINE', 'INVOICE',
                                    'CUSTOMER', 'EMPLOYEE', 'TRACK', 'PLAYLIST',
                                    'MEDIA_TYPE', 'GENRE', 'ALBUM', 'ARTIST'))
    LOOP
      EXECUTE IMMEDIATE 'DROP TABLE &schema_name.."' || t.table_name
                     || '" CASCADE CONSTRAINTS PURGE';
    END LOOP;
  END IF;
END;
/

-- All following objects are created in the Chinook schema
ALTER SESSION SET CURRENT_SCHEMA = &schema_name;

/*******************************************************************************
   2. Create tables (parents first)
********************************************************************************/

-- ARTIST ----------------------------------------------------------------------
CREATE TABLE artist
(
    artist_id   NUMBER(10)          NOT NULL,
    name        VARCHAR2(120 CHAR),
    CONSTRAINT artist_pkey PRIMARY KEY (artist_id)
);

COMMENT ON TABLE artist IS
  'Music artists and bands (e.g. AC/DC, Aerosmith). Parent of ALBUM. 275 rows in the sample data.';
COMMENT ON COLUMN artist.artist_id IS
  'Primary key. Surrogate identifier of the artist.';
COMMENT ON COLUMN artist.name IS
  'Artist or band name as displayed in the store, e.g. ''Led Zeppelin''.';

-- ALBUM -----------------------------------------------------------------------
CREATE TABLE album
(
    album_id    NUMBER(10)          NOT NULL,
    title       VARCHAR2(160 CHAR)  NOT NULL,
    artist_id   NUMBER(10)          NOT NULL,
    CONSTRAINT album_pkey PRIMARY KEY (album_id)
);

COMMENT ON TABLE album IS
  'Music albums. Each album belongs to exactly one artist and contains one or more tracks. 347 rows in the sample data.';
COMMENT ON COLUMN album.album_id IS
  'Primary key. Surrogate identifier of the album.';
COMMENT ON COLUMN album.title IS
  'Album title, e.g. ''For Those About To Rock We Salute You''.';
COMMENT ON COLUMN album.artist_id IS
  'Foreign key to ARTIST.ARTIST_ID - the artist who released the album.';

-- GENRE -----------------------------------------------------------------------
CREATE TABLE genre
(
    genre_id    NUMBER(10)          NOT NULL,
    name        VARCHAR2(120 CHAR),
    CONSTRAINT genre_pkey PRIMARY KEY (genre_id)
);

COMMENT ON TABLE genre IS
  'Lookup table of music genres (Rock, Jazz, Metal, ...). Referenced by TRACK. 25 rows in the sample data.';
COMMENT ON COLUMN genre.genre_id IS
  'Primary key. Identifier of the genre.';
COMMENT ON COLUMN genre.name IS
  'Genre name, e.g. ''Rock'', ''Latin'', ''Classical''.';

-- MEDIA_TYPE ------------------------------------------------------------------
CREATE TABLE media_type
(
    media_type_id NUMBER(10)        NOT NULL,
    name          VARCHAR2(120 CHAR),
    CONSTRAINT media_type_pkey PRIMARY KEY (media_type_id)
);

COMMENT ON TABLE media_type IS
  'Lookup table of digital file formats in which tracks are sold. Referenced by TRACK. 5 rows in the sample data.';
COMMENT ON COLUMN media_type.media_type_id IS
  'Primary key. Identifier of the media type.';
COMMENT ON COLUMN media_type.name IS
  'File format description, e.g. ''MPEG audio file'', ''Protected AAC audio file'', ''Purchased AAC audio file''.';

-- PLAYLIST --------------------------------------------------------------------
CREATE TABLE playlist
(
    playlist_id NUMBER(10)          NOT NULL,
    name        VARCHAR2(120 CHAR),
    CONSTRAINT playlist_pkey PRIMARY KEY (playlist_id)
);

COMMENT ON TABLE playlist IS
  'Curated playlists (e.g. Music, Movies, Grunge, Heavy Metal Classic). Tracks are linked through PLAYLIST_TRACK. 18 rows in the sample data.';
COMMENT ON COLUMN playlist.playlist_id IS
  'Primary key. Identifier of the playlist.';
COMMENT ON COLUMN playlist.name IS
  'Playlist name as shown to customers.';

-- TRACK -----------------------------------------------------------------------
CREATE TABLE track
(
    track_id      NUMBER(10)          NOT NULL,
    name          VARCHAR2(200 CHAR)  NOT NULL,
    album_id      NUMBER(10),
    media_type_id NUMBER(10)          NOT NULL,
    genre_id      NUMBER(10),
    composer      VARCHAR2(220 CHAR),
    milliseconds  NUMBER(10)          NOT NULL,
    bytes         NUMBER(10),
    unit_price    NUMBER(10,2)        NOT NULL,
    CONSTRAINT track_pkey               PRIMARY KEY (track_id),
    CONSTRAINT track_milliseconds_chk   CHECK (milliseconds > 0),
    CONSTRAINT track_bytes_chk          CHECK (bytes IS NULL OR bytes >= 0),
    CONSTRAINT track_unit_price_chk     CHECK (unit_price >= 0)
);

COMMENT ON TABLE track IS
  'Individual songs / audio or video items available for purchase - the central catalogue table. 3,503 rows in the sample data.';
COMMENT ON COLUMN track.track_id IS
  'Primary key. Identifier of the track.';
COMMENT ON COLUMN track.name IS
  'Track (song) title.';
COMMENT ON COLUMN track.album_id IS
  'Foreign key to ALBUM.ALBUM_ID - album the track appears on. NULL allowed for tracks not on an album.';
COMMENT ON COLUMN track.media_type_id IS
  'Foreign key to MEDIA_TYPE.MEDIA_TYPE_ID - file format of the track.';
COMMENT ON COLUMN track.genre_id IS
  'Foreign key to GENRE.GENRE_ID - musical genre. NULL when unknown.';
COMMENT ON COLUMN track.composer IS
  'Composer(s) / songwriter(s), comma or slash separated. NULL when unknown (about 28% of tracks).';
COMMENT ON COLUMN track.milliseconds IS
  'Duration of the track in milliseconds (divide by 60000 for minutes). Must be > 0.';
COMMENT ON COLUMN track.bytes IS
  'File size of the track in bytes.';
COMMENT ON COLUMN track.unit_price IS
  'List price of one track in USD (0.99 for audio, 1.99 for video in the sample data).';

-- EMPLOYEE --------------------------------------------------------------------
CREATE TABLE employee
(
    employee_id NUMBER(10)          NOT NULL,
    last_name   VARCHAR2(20 CHAR)   NOT NULL,
    first_name  VARCHAR2(20 CHAR)   NOT NULL,
    title       VARCHAR2(30 CHAR),
    reports_to  NUMBER(10),
    birth_date  DATE,
    hire_date   DATE,
    address     VARCHAR2(70 CHAR),
    city        VARCHAR2(40 CHAR),
    state       VARCHAR2(40 CHAR),
    country     VARCHAR2(40 CHAR),
    postal_code VARCHAR2(10 CHAR),
    phone       VARCHAR2(24 CHAR),
    fax         VARCHAR2(24 CHAR),
    email       VARCHAR2(60 CHAR),
    CONSTRAINT employee_pkey           PRIMARY KEY (employee_id),
    CONSTRAINT employee_reports_to_chk CHECK (reports_to IS NULL OR reports_to <> employee_id)
);

COMMENT ON TABLE employee IS
  'Staff of the Chinook music store. Self-referencing hierarchy via REPORTS_TO, sales support agents are assigned to customers. 8 rows in the sample data.';
COMMENT ON COLUMN employee.employee_id IS
  'Primary key. Identifier of the employee.';
COMMENT ON COLUMN employee.last_name IS
  'Family name / surname.';
COMMENT ON COLUMN employee.first_name IS
  'Given name.';
COMMENT ON COLUMN employee.title IS
  'Job title, e.g. ''General Manager'', ''Sales Support Agent'', ''IT Staff''.';
COMMENT ON COLUMN employee.reports_to IS
  'Foreign key to EMPLOYEE.EMPLOYEE_ID - the direct manager. NULL for the top of the hierarchy (General Manager).';
COMMENT ON COLUMN employee.birth_date IS
  'Date of birth (time part not used).';
COMMENT ON COLUMN employee.hire_date IS
  'Date the employee joined the company (time part not used).';
COMMENT ON COLUMN employee.address IS
  'Street address.';
COMMENT ON COLUMN employee.city IS
  'City of residence.';
COMMENT ON COLUMN employee.state IS
  'State / province code, e.g. ''AB'' (Alberta).';
COMMENT ON COLUMN employee.country IS
  'Country name.';
COMMENT ON COLUMN employee.postal_code IS
  'Postal / ZIP code.';
COMMENT ON COLUMN employee.phone IS
  'Phone number in international format, e.g. ''+1 (780) 428-9482''.';
COMMENT ON COLUMN employee.fax IS
  'Fax number in international format.';
COMMENT ON COLUMN employee.email IS
  'Company e-mail address.';

-- CUSTOMER --------------------------------------------------------------------
CREATE TABLE customer
(
    customer_id    NUMBER(10)          NOT NULL,
    first_name     VARCHAR2(40 CHAR)   NOT NULL,
    last_name      VARCHAR2(20 CHAR)   NOT NULL,
    company        VARCHAR2(80 CHAR),
    address        VARCHAR2(70 CHAR),
    city           VARCHAR2(40 CHAR),
    state          VARCHAR2(40 CHAR),
    country        VARCHAR2(40 CHAR),
    postal_code    VARCHAR2(10 CHAR),
    phone          VARCHAR2(24 CHAR),
    fax            VARCHAR2(24 CHAR),
    email          VARCHAR2(60 CHAR)   NOT NULL,
    support_rep_id NUMBER(10),
    CONSTRAINT customer_pkey PRIMARY KEY (customer_id)
);

COMMENT ON TABLE customer IS
  'Customers who buy tracks from the store, from 24 countries. Each customer may have an assigned sales support employee. 59 rows in the sample data.';
COMMENT ON COLUMN customer.customer_id IS
  'Primary key. Identifier of the customer.';
COMMENT ON COLUMN customer.first_name IS
  'Given name (may contain accented / non-ASCII characters).';
COMMENT ON COLUMN customer.last_name IS
  'Family name / surname.';
COMMENT ON COLUMN customer.company IS
  'Employer / company name for business customers. NULL for private customers.';
COMMENT ON COLUMN customer.address IS
  'Street address.';
COMMENT ON COLUMN customer.city IS
  'City.';
COMMENT ON COLUMN customer.state IS
  'State / province / region code. NULL in countries without states.';
COMMENT ON COLUMN customer.country IS
  'Country name, e.g. ''Brazil'', ''Germany'', ''USA''.';
COMMENT ON COLUMN customer.postal_code IS
  'Postal / ZIP code. NULL when not applicable.';
COMMENT ON COLUMN customer.phone IS
  'Phone number in international format.';
COMMENT ON COLUMN customer.fax IS
  'Fax number in international format. NULL for most customers.';
COMMENT ON COLUMN customer.email IS
  'Customer e-mail address (mandatory - used as login/contact).';
COMMENT ON COLUMN customer.support_rep_id IS
  'Foreign key to EMPLOYEE.EMPLOYEE_ID - the sales support agent responsible for this customer.';

-- INVOICE ---------------------------------------------------------------------
CREATE TABLE invoice
(
    invoice_id          NUMBER(10)          NOT NULL,
    customer_id         NUMBER(10)          NOT NULL,
    invoice_date        DATE                NOT NULL,
    billing_address     VARCHAR2(70 CHAR),
    billing_city        VARCHAR2(40 CHAR),
    billing_state       VARCHAR2(40 CHAR),
    billing_country     VARCHAR2(40 CHAR),
    billing_postal_code VARCHAR2(10 CHAR),
    total               NUMBER(10,2)        NOT NULL,
    CONSTRAINT invoice_pkey      PRIMARY KEY (invoice_id),
    CONSTRAINT invoice_total_chk CHECK (total >= 0)
);

COMMENT ON TABLE invoice IS
  'Sales invoice header - one row per purchase by a customer. Line items are in INVOICE_LINE. 412 rows covering 2021-01-01 to 2025-09-07.';
COMMENT ON COLUMN invoice.invoice_id IS
  'Primary key. Invoice number.';
COMMENT ON COLUMN invoice.customer_id IS
  'Foreign key to CUSTOMER.CUSTOMER_ID - the buyer.';
COMMENT ON COLUMN invoice.invoice_date IS
  'Date of the purchase (time part not used).';
COMMENT ON COLUMN invoice.billing_address IS
  'Billing street address, copied from the customer at the time of sale.';
COMMENT ON COLUMN invoice.billing_city IS
  'Billing city.';
COMMENT ON COLUMN invoice.billing_state IS
  'Billing state / province code. NULL in countries without states.';
COMMENT ON COLUMN invoice.billing_country IS
  'Billing country - useful for sales-by-country reporting.';
COMMENT ON COLUMN invoice.billing_postal_code IS
  'Billing postal / ZIP code.';
COMMENT ON COLUMN invoice.total IS
  'Invoice total in USD = SUM(INVOICE_LINE.UNIT_PRICE * QUANTITY) for this invoice.';

-- INVOICE_LINE ----------------------------------------------------------------
CREATE TABLE invoice_line
(
    invoice_line_id NUMBER(10)      NOT NULL,
    invoice_id      NUMBER(10)      NOT NULL,
    track_id        NUMBER(10)      NOT NULL,
    unit_price      NUMBER(10,2)    NOT NULL,
    quantity        NUMBER(10)      NOT NULL,
    CONSTRAINT invoice_line_pkey           PRIMARY KEY (invoice_line_id),
    CONSTRAINT invoice_line_unit_price_chk CHECK (unit_price >= 0),
    CONSTRAINT invoice_line_quantity_chk   CHECK (quantity > 0)
);

COMMENT ON TABLE invoice_line IS
  'Invoice line items - one row per track sold on an invoice. 2,240 rows in the sample data.';
COMMENT ON COLUMN invoice_line.invoice_line_id IS
  'Primary key. Identifier of the line item.';
COMMENT ON COLUMN invoice_line.invoice_id IS
  'Foreign key to INVOICE.INVOICE_ID - the invoice this line belongs to.';
COMMENT ON COLUMN invoice_line.track_id IS
  'Foreign key to TRACK.TRACK_ID - the track that was sold.';
COMMENT ON COLUMN invoice_line.unit_price IS
  'Price per unit in USD charged at the time of sale (may differ from current TRACK.UNIT_PRICE).';
COMMENT ON COLUMN invoice_line.quantity IS
  'Number of units sold on this line. Must be > 0 (always 1 in the sample data).';

-- PLAYLIST_TRACK --------------------------------------------------------------
CREATE TABLE playlist_track
(
    playlist_id NUMBER(10)  NOT NULL,
    track_id    NUMBER(10)  NOT NULL,
    CONSTRAINT playlist_track_pkey PRIMARY KEY (playlist_id, track_id)
);

COMMENT ON TABLE playlist_track IS
  'Many-to-many association between PLAYLIST and TRACK: which tracks appear on which playlists. 8,715 rows in the sample data.';
COMMENT ON COLUMN playlist_track.playlist_id IS
  'Part of primary key. Foreign key to PLAYLIST.PLAYLIST_ID.';
COMMENT ON COLUMN playlist_track.track_id IS
  'Part of primary key. Foreign key to TRACK.TRACK_ID.';

/*******************************************************************************
   3. Foreign keys and supporting indexes
      (Oracle does not index FK columns automatically; these indexes avoid
       table locks on parent DELETE/UPDATE and speed up joins.)
********************************************************************************/
ALTER TABLE album ADD CONSTRAINT album_artist_id_fkey
    FOREIGN KEY (artist_id) REFERENCES artist (artist_id);
CREATE INDEX album_artist_id_idx ON album (artist_id);

ALTER TABLE track ADD CONSTRAINT track_album_id_fkey
    FOREIGN KEY (album_id) REFERENCES album (album_id);
CREATE INDEX track_album_id_idx ON track (album_id);

ALTER TABLE track ADD CONSTRAINT track_genre_id_fkey
    FOREIGN KEY (genre_id) REFERENCES genre (genre_id);
CREATE INDEX track_genre_id_idx ON track (genre_id);

ALTER TABLE track ADD CONSTRAINT track_media_type_id_fkey
    FOREIGN KEY (media_type_id) REFERENCES media_type (media_type_id);
CREATE INDEX track_media_type_id_idx ON track (media_type_id);

ALTER TABLE employee ADD CONSTRAINT employee_reports_to_fkey
    FOREIGN KEY (reports_to) REFERENCES employee (employee_id);
CREATE INDEX employee_reports_to_idx ON employee (reports_to);

ALTER TABLE customer ADD CONSTRAINT customer_support_rep_id_fkey
    FOREIGN KEY (support_rep_id) REFERENCES employee (employee_id);
CREATE INDEX customer_support_rep_id_idx ON customer (support_rep_id);

ALTER TABLE invoice ADD CONSTRAINT invoice_customer_id_fkey
    FOREIGN KEY (customer_id) REFERENCES customer (customer_id);
CREATE INDEX invoice_customer_id_idx ON invoice (customer_id);

ALTER TABLE invoice_line ADD CONSTRAINT invoice_line_invoice_id_fkey
    FOREIGN KEY (invoice_id) REFERENCES invoice (invoice_id);
CREATE INDEX invoice_line_invoice_id_idx ON invoice_line (invoice_id);

ALTER TABLE invoice_line ADD CONSTRAINT invoice_line_track_id_fkey
    FOREIGN KEY (track_id) REFERENCES track (track_id);
CREATE INDEX invoice_line_track_id_idx ON invoice_line (track_id);

ALTER TABLE playlist_track ADD CONSTRAINT pl_track_playlist_id_fkey
    FOREIGN KEY (playlist_id) REFERENCES playlist (playlist_id);
-- (playlist_id is the leading column of the PK index, so no extra index needed)

ALTER TABLE playlist_track ADD CONSTRAINT pl_track_track_id_fkey
    FOREIGN KEY (track_id) REFERENCES track (track_id);
CREATE INDEX playlist_track_track_id_idx ON playlist_track (track_id);

/*******************************************************************************
   4. Summary
********************************************************************************/
SET FEEDBACK ON
PROMPT
PROMPT Chinook schema created. Tables and their descriptions:
COLUMN table_name FORMAT A16
COLUMN comments   FORMAT A90 WORD_WRAPPED
SELECT table_name, comments
  FROM all_tab_comments
 WHERE owner = '&schema_name'
   AND table_name IN ('ARTIST', 'ALBUM', 'GENRE', 'MEDIA_TYPE', 'PLAYLIST', 'TRACK',
                      'EMPLOYEE', 'CUSTOMER', 'INVOICE', 'INVOICE_LINE', 'PLAYLIST_TRACK')
 ORDER BY table_name;

PROMPT Next step: run @chinook_data.sql to load the data.
