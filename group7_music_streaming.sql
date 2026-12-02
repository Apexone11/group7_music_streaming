-- ==========================================================================
-- IS410 Class Project - Music Streaming System
-- Group 7
--
-- Group Members:
--   Abdul Fornah
--   Andy Pham
--   Randy Doan
--   Rawza Bari
--   Travis Warden
--
-- Instructor: Neha Singh
-- Database: Oracle SQL
--
-- Run order: 1 Cleanup, 2 Create tables, 3 Indexes, 4 Insert data,
--            5 SELECT queries, 6 UPDATE statements, 7 Security
-- ==========================================================================


-- ==========================================================================
-- SECTION 1: CLEANUP (child tables first, then parent tables)
-- On a brand new schema these lines report "table does not exist".
-- That is expected. After the first run they drop the old tables.
-- ==========================================================================

DROP TABLE Subscription_Payment_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Artist_Payout_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Artist_Follower_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Stream_History_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Playlist_Track_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Playlist_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Track_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Album_Genre_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Album_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Genre_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Administrator_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Artist_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Listener_T CASCADE CONSTRAINTS PURGE;
DROP TABLE Account_T CASCADE CONSTRAINTS PURGE;


-- ==========================================================================
-- SECTION 2: CREATE TABLES (parent tables first)
-- ==========================================================================
-- --------------------------------------------------------------------------
-- Account_T (supertype). Every account is exactly one of Listener, Artist,
-- or Admin. Account_Status lets us close an account without deleting it,
-- so stream and payout history is kept.
-- --------------------------------------------------------------------------
CREATE TABLE Account_T
(
    Account_ID     NUMBER(10)   PRIMARY KEY,
    Name           VARCHAR2(50) NOT NULL,
    Email          VARCHAR2(60) NOT NULL,
    Join_Date      DATE DEFAULT SYSDATE NOT NULL,
    Account_Type   VARCHAR2(15) NOT NULL,
    Account_Status VARCHAR2(10) DEFAULT 'Active' NOT NULL,
    CONSTRAINT Account_Email_UQ UNIQUE (Email),
    CONSTRAINT Account_Email_CK CHECK (REGEXP_LIKE(Email, '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')),
    CONSTRAINT Account_Type_CK CHECK (Account_Type IN ('Listener', 'Artist', 'Admin')),
    CONSTRAINT Account_Status_CK CHECK (Account_Status IN ('Active', 'Closed'))
);

-- --------------------------------------------------------------------------
-- Listener_T (subtype of Account)
-- --------------------------------------------------------------------------
CREATE TABLE Listener_T
(
    Account_ID        NUMBER(10)   PRIMARY KEY,
    Subscription_Type VARCHAR2(20) NOT NULL,
    CONSTRAINT Listener_Account_FK FOREIGN KEY (Account_ID) REFERENCES Account_T (Account_ID) ON DELETE CASCADE,
    CONSTRAINT Listener_SubType_CK CHECK (Subscription_Type IN ('Free', 'Premium', 'Student', 'Family'))
);

-- --------------------------------------------------------------------------
-- Artist_T (subtype of Account)
-- --------------------------------------------------------------------------
CREATE TABLE Artist_T
(
    Account_ID      NUMBER(10)   PRIMARY KEY,
    Stage_Name      VARCHAR2(50) NOT NULL,
    Bio             VARCHAR2(500),
    Verified_Status CHAR(1) DEFAULT 'N' NOT NULL,
    CONSTRAINT Artist_Account_FK FOREIGN KEY (Account_ID) REFERENCES Account_T (Account_ID) ON DELETE CASCADE,
    CONSTRAINT Artist_Verified_CK CHECK (Verified_Status IN ('Y', 'N'))
);

-- --------------------------------------------------------------------------
-- Administrator_T (subtype of Account). Clearance levels are 1 to 4.
-- --------------------------------------------------------------------------
CREATE TABLE Administrator_T
(
    Account_ID      NUMBER(10)   PRIMARY KEY,
    Clearance_Level NUMBER(1)    NOT NULL,
    Role_Title      VARCHAR2(40) NOT NULL,
    CONSTRAINT Administrator_Account_FK FOREIGN KEY (Account_ID) REFERENCES Account_T (Account_ID) ON DELETE CASCADE,
    CONSTRAINT Administrator_Clearance_CK CHECK (Clearance_Level BETWEEN 1 AND 4)
);

-- --------------------------------------------------------------------------
-- Genre_T (lookup table). Added after peer feedback so an album can have
-- more than one genre.
-- --------------------------------------------------------------------------
CREATE TABLE Genre_T
(
    Genre_ID   NUMBER(10)   PRIMARY KEY,
    Genre_Name VARCHAR2(30) NOT NULL,
    CONSTRAINT Genre_Name_UQ UNIQUE (Genre_Name)
);

-- --------------------------------------------------------------------------
-- Album_T. Every album belongs to one artist.
-- Cover_Image_URL stores where the cover art is kept.
-- --------------------------------------------------------------------------
CREATE TABLE Album_T
(
    Album_ID        NUMBER(10)   PRIMARY KEY,
    Title           VARCHAR2(50) NOT NULL,
    Release_Date    DATE         NOT NULL,
    Artist_ID       NUMBER(10)   NOT NULL,
    Cover_Image_URL VARCHAR2(255),
    CONSTRAINT Album_Artist_FK FOREIGN KEY (Artist_ID) REFERENCES Artist_T (Account_ID) ON DELETE CASCADE
);

-- --------------------------------------------------------------------------
-- Album_Genre_T (bridge table: Album M:N Genre)
-- --------------------------------------------------------------------------
CREATE TABLE Album_Genre_T
(
    Album_ID NUMBER(10) NOT NULL,
    Genre_ID NUMBER(10) NOT NULL,
    CONSTRAINT Album_Genre_PK PRIMARY KEY (Album_ID, Genre_ID),
    CONSTRAINT Album_Genre_Album_FK FOREIGN KEY (Album_ID) REFERENCES Album_T (Album_ID) ON DELETE CASCADE,
    CONSTRAINT Album_Genre_Genre_FK FOREIGN KEY (Genre_ID) REFERENCES Genre_T (Genre_ID)
);

-- --------------------------------------------------------------------------
-- Track_T. A track cannot exist without an album. Duration is in seconds.
-- --------------------------------------------------------------------------
CREATE TABLE Track_T
(
    Track_ID NUMBER(10)   PRIMARY KEY,
    Title    VARCHAR2(50) NOT NULL,
    Duration NUMBER(6)    NOT NULL,
    Album_ID NUMBER(10)   NOT NULL,
    CONSTRAINT Track_Album_FK FOREIGN KEY (Album_ID) REFERENCES Album_T (Album_ID) ON DELETE CASCADE,
    CONSTRAINT Track_Duration_CK CHECK (Duration > 0)
);

-- --------------------------------------------------------------------------
-- Playlist_T
-- --------------------------------------------------------------------------
CREATE TABLE Playlist_T
(
    Playlist_ID   NUMBER(10)   PRIMARY KEY,
    Playlist_Name VARCHAR2(50) NOT NULL,
    Creation_Date DATE         NOT NULL,
    Listener_ID   NUMBER(10)   NOT NULL,
    CONSTRAINT Playlist_Listener_FK FOREIGN KEY (Listener_ID) REFERENCES Listener_T (Account_ID) ON DELETE CASCADE
);

-- --------------------------------------------------------------------------
-- Playlist_Track_T (bridge table: Playlist M:N Track)
-- --------------------------------------------------------------------------
CREATE TABLE Playlist_Track_T
(
    Playlist_ID NUMBER(10) NOT NULL,
    Track_ID    NUMBER(10) NOT NULL,
    Date_Added  DATE       NOT NULL,
    Track_Order NUMBER(10) NOT NULL,
    CONSTRAINT Playlist_Track_PK PRIMARY KEY (Playlist_ID, Track_ID),
    CONSTRAINT Playlist_Track_Playlist_FK FOREIGN KEY (Playlist_ID) REFERENCES Playlist_T (Playlist_ID) ON DELETE CASCADE,
    CONSTRAINT Playlist_Track_Track_FK FOREIGN KEY (Track_ID) REFERENCES Track_T (Track_ID) ON DELETE CASCADE,
    CONSTRAINT Playlist_Track_Order_CK CHECK (Track_Order > 0),
    CONSTRAINT Playlist_Track_Order_UQ UNIQUE (Playlist_ID, Track_Order)
);

-- --------------------------------------------------------------------------
-- Stream_History_T. One row per play. Seconds_Played was added after peer
-- feedback: a play only counts toward payouts if it lasted 30 seconds or more.
-- No ON DELETE CASCADE here, so stream records are kept for payouts.
-- --------------------------------------------------------------------------
CREATE TABLE Stream_History_T
(
    Stream_ID        NUMBER(10) PRIMARY KEY,
    Stream_Timestamp TIMESTAMP  NOT NULL,
    Listener_ID      NUMBER(10) NOT NULL,
    Track_ID         NUMBER(10) NOT NULL,
    Seconds_Played   NUMBER(6)  NOT NULL,
    CONSTRAINT Stream_History_Listener_FK FOREIGN KEY (Listener_ID) REFERENCES Listener_T (Account_ID),
    CONSTRAINT Stream_History_Track_FK FOREIGN KEY (Track_ID) REFERENCES Track_T (Track_ID),
    CONSTRAINT Stream_History_Seconds_CK CHECK (Seconds_Played >= 0)
);

-- --------------------------------------------------------------------------
-- Artist_Follower_T (bridge table: Listener M:N Artist)
-- --------------------------------------------------------------------------
CREATE TABLE Artist_Follower_T
(
    Listener_ID NUMBER(10) NOT NULL,
    Artist_ID   NUMBER(10) NOT NULL,
    Follow_Date DATE       NOT NULL,
    CONSTRAINT Artist_Follower_PK PRIMARY KEY (Listener_ID, Artist_ID),
    CONSTRAINT Artist_Follower_Listener_FK FOREIGN KEY (Listener_ID) REFERENCES Listener_T (Account_ID) ON DELETE CASCADE,
    CONSTRAINT Artist_Follower_Artist_FK FOREIGN KEY (Artist_ID) REFERENCES Artist_T (Account_ID) ON DELETE CASCADE
);

-- --------------------------------------------------------------------------
-- Artist_Payout_T. No ON DELETE CASCADE on Artist_ID, so financial records
-- cannot be deleted with the artist.
-- --------------------------------------------------------------------------
CREATE TABLE Artist_Payout_T
(
    Payout_ID      NUMBER(10)   PRIMARY KEY,
    Amount         NUMBER(10,2) NOT NULL,
    Payout_Date    DATE         NOT NULL,
    Payment_Method VARCHAR2(30) NOT NULL,
    Artist_ID      NUMBER(10)   NOT NULL,
    Approved_By    NUMBER(10),
    CONSTRAINT Artist_Payout_Artist_FK FOREIGN KEY (Artist_ID) REFERENCES Artist_T (Account_ID),
    CONSTRAINT Artist_Payout_Admin_FK FOREIGN KEY (Approved_By) REFERENCES Administrator_T (Account_ID) ON DELETE SET NULL,
    CONSTRAINT Artist_Payout_Amount_CK CHECK (Amount >= 0),
    CONSTRAINT Artist_Payout_Method_CK CHECK (Payment_Method IN ('Bank Transfer', 'PayPal', 'Check'))
);

-- --------------------------------------------------------------------------
-- Subscription_Payment_T. Added after peer feedback to show how the
-- platform earns revenue. No ON DELETE CASCADE, so payments are kept.
-- --------------------------------------------------------------------------
CREATE TABLE Subscription_Payment_T
(
    Payment_ID     NUMBER(10)   PRIMARY KEY,
    Amount         NUMBER(10,2) NOT NULL,
    Payment_Date   DATE         NOT NULL,
    Payment_Method VARCHAR2(30) NOT NULL,
    Listener_ID    NUMBER(10)   NOT NULL,
    CONSTRAINT Sub_Payment_Listener_FK FOREIGN KEY (Listener_ID) REFERENCES Listener_T (Account_ID),
    CONSTRAINT Sub_Payment_Amount_CK CHECK (Amount > 0),
    CONSTRAINT Sub_Payment_Method_CK CHECK (Payment_Method IN ('Credit Card', 'Debit Card', 'PayPal'))
);


-- ==========================================================================
-- SECTION 3: INDEXES (optimization)
-- Oracle already indexes every primary key and unique column. These extra
-- indexes cover the foreign keys and filter columns our queries use, so
-- Oracle does not have to scan the whole table.
-- ==========================================================================

CREATE INDEX idx_stream_track      ON Stream_History_T(Track_ID);       -- streams per track (payouts)
CREATE INDEX idx_stream_listener   ON Stream_History_T(Listener_ID);    -- listener history
CREATE INDEX idx_album_artist      ON Album_T(Artist_ID);               -- albums by artist
CREATE INDEX idx_album_release     ON Album_T(Release_Date);            -- discovery search by date
CREATE INDEX idx_albumgenre_genre  ON Album_Genre_T(Genre_ID);          -- albums in a genre
CREATE INDEX idx_track_album       ON Track_T(Album_ID);                -- tracks in an album
CREATE INDEX idx_playlist_listener ON Playlist_T(Listener_ID);          -- a listener's playlists
CREATE INDEX idx_pltrack_track     ON Playlist_Track_T(Track_ID);       -- playlists containing a track
CREATE INDEX idx_follower_artist   ON Artist_Follower_T(Artist_ID);     -- follower counts
CREATE INDEX idx_payout_artist     ON Artist_Payout_T(Artist_ID);       -- payout history
CREATE INDEX idx_subpay_listener   ON Subscription_Payment_T(Listener_ID); -- a listener's payments


-- ==========================================================================
-- SECTION 4: INSERT SAMPLE DATA (parent tables before child tables)
-- Accounts 1-10 = Listeners, 11-17 = Artists, 18-20 = Administrators
-- ==========================================================================

-- Account_T (Account_Status: Active or Closed)
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (1, 'Maya Johnson', 'maya.johnson@example.com', DATE '2024-02-14', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (2, 'Kevin Osei', 'kevin.osei@example.com', DATE '2024-05-03', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (3, 'Sofia Ramirez', 'sofia.ramirez@example.com', DATE '2024-08-21', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (4, 'Daniel Kim', 'daniel.kim@example.com', DATE '2024-11-09', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (5, 'Aisha Bello', 'aisha.bello@example.com', DATE '2025-01-17', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (6, 'Tyler Brooks', 'tyler.brooks@example.com', DATE '2025-03-30', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (7, 'Hannah Nguyen', 'hannah.nguyen@example.com', DATE '2025-06-12', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (8, 'Marcus Reed', 'marcus.reed@example.com', DATE '2025-09-05', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (9, 'Grace Mensah', 'grace.mensah@example.com', DATE '2026-01-22', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (10, 'Lucas Ortiz', 'lucas.ortiz@example.com', DATE '2026-04-08', 'Listener', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (11, 'Jordan Ellis', 'jordan.ellis@example.com', DATE '2024-01-10', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (12, 'Amara Okafor', 'amara.okafor@example.com', DATE '2024-03-02', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (13, 'Ethan Walsh', 'ethan.walsh@example.com', DATE '2024-06-18', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (14, 'Priya Desai', 'priya.desai@example.com', DATE '2024-09-27', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (15, 'Caleb Turner', 'caleb.turner@example.com', DATE '2025-02-11', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (16, 'Naomi Clarke', 'naomi.clarke@example.com', DATE '2025-07-04', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (17, 'Omar Haddad', 'omar.haddad@example.com', DATE '2026-02-19', 'Artist', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (18, 'Rachel Stone', 'rachel.stone@example.com', DATE '2024-01-02', 'Admin', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (19, 'Victor Chen', 'victor.chen@example.com', DATE '2024-04-15', 'Admin', 'Active');
INSERT INTO Account_T (Account_ID, Name, Email, Join_Date, Account_Type, Account_Status) VALUES (20, 'Leah Patel', 'leah.patel@example.com', DATE '2025-05-20', 'Admin', 'Active');

-- Listener_T
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (1, 'Premium');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (2, 'Free');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (3, 'Student');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (4, 'Family');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (5, 'Premium');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (6, 'Free');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (7, 'Student');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (8, 'Premium');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (9, 'Free');
INSERT INTO Listener_T (Account_ID, Subscription_Type) VALUES (10, 'Family');

-- Artist_T
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (11, 'Kairo Blaze', 'Baltimore rapper blending boom bap with modern trap.', 'Y');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (12, 'Amara Sol', 'Afrobeats singer and songwriter from Lagos.', 'Y');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (13, 'Velvet Harbor', 'Indie rock band built around big guitars and quiet verses.', 'N');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (14, 'Luna Marisol', 'Bedroom pop producer and vocalist.', 'Y');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (15, 'Echo Drift', 'Electronic producer focused on ambient and house.', 'N');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (16, 'Naomi Blue', 'R and B vocalist with a jazz background.', 'Y');
INSERT INTO Artist_T (Account_ID, Stage_Name, Bio, Verified_Status) VALUES (17, 'Solstice Kid', NULL, 'N');

-- Administrator_T
INSERT INTO Administrator_T (Account_ID, Clearance_Level, Role_Title) VALUES (18, 4, 'System Administrator');
INSERT INTO Administrator_T (Account_ID, Clearance_Level, Role_Title) VALUES (19, 3, 'Finance Manager');
INSERT INTO Administrator_T (Account_ID, Clearance_Level, Role_Title) VALUES (20, 2, 'Content Moderator');

-- Genre_T
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (1, 'Hip Hop');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (2, 'Afrobeats');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (3, 'Rock');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (4, 'Pop');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (5, 'Electronic');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (6, 'R and B');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (7, 'Jazz');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (8, 'Indie');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (9, 'Ambient');
INSERT INTO Genre_T (Genre_ID, Genre_Name) VALUES (10, 'Soul');

-- Album_T
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (1, 'Charm City Nights', DATE '2024-04-12', 11, 'https://cdn.group7music.example/covers/001-charm-city-nights.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (2, 'Back Alley Gospel', DATE '2025-08-29', 11, 'https://cdn.group7music.example/covers/002-back-alley-gospel.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (3, 'Lagos Sunrise', DATE '2024-06-07', 12, 'https://cdn.group7music.example/covers/003-lagos-sunrise.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (4, 'Golden Hour', DATE '2025-11-14', 12, 'https://cdn.group7music.example/covers/004-golden-hour.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (5, 'Static Coastline', DATE '2024-10-04', 13, 'https://cdn.group7music.example/covers/005-static-coastline.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (6, 'Paper Lanterns', DATE '2025-02-21', 14, 'https://cdn.group7music.example/covers/006-paper-lanterns.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (7, 'Soft Focus', DATE '2026-03-13', 14, 'https://cdn.group7music.example/covers/007-soft-focus.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (8, 'Low Tide Signals', DATE '2025-05-16', 15, 'https://cdn.group7music.example/covers/008-low-tide-signals.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (9, 'Night Bus', DATE '2026-06-26', 15, 'https://cdn.group7music.example/covers/009-night-bus.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (10, 'Blue Velvet Hours', DATE '2025-10-10', 16, 'https://cdn.group7music.example/covers/010-blue-velvet-hours.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (11, 'Late Set', DATE '2026-08-07', 16, 'https://cdn.group7music.example/covers/011-late-set.jpg');
INSERT INTO Album_T (Album_ID, Title, Release_Date, Artist_ID, Cover_Image_URL) VALUES (12, 'First Light', DATE '2026-05-01', 17, 'https://cdn.group7music.example/covers/012-first-light.jpg');

-- Album_Genre_T (an album can have more than one genre)
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (1, 1);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (2, 1);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (2, 10);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (3, 2);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (4, 2);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (4, 4);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (5, 3);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (5, 8);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (6, 4);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (6, 8);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (7, 4);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (8, 5);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (8, 9);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (9, 5);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (10, 6);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (10, 10);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (11, 7);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (11, 10);
INSERT INTO Album_Genre_T (Album_ID, Genre_ID) VALUES (12, 1);

-- Track_T (Duration is in seconds)
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (1, 'Harbor Lights', 187, 1);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (2, 'Rowhouse Dreams', 229, 1);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (3, 'Light Rail', 154, 1);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (4, 'Sunday Hustle', 234, 2);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (5, 'Mercy Rule', 173, 2);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (6, 'Corner Choir', 226, 2);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (7, 'Third Mainland', 268, 3);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (8, 'Market Day', 203, 3);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (9, 'Ocean Breeze', 200, 3);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (10, 'Golden Hour', 193, 4);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (11, 'Dance For Me', 191, 4);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (12, 'Afro Heat', 271, 4);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (13, 'Saltwater Radio', 162, 5);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (14, 'Undertow', 233, 5);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (15, 'Pier Lights', 209, 5);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (16, 'Paper Lanterns', 255, 6);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (17, 'Glow Stick Heart', 265, 6);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (18, 'Daydream Club', 175, 6);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (19, 'Soft Focus', 289, 7);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (20, 'Polaroid', 189, 7);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (21, 'Slow Motion', 293, 7);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (22, 'Low Tide', 268, 8);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (23, 'Signal Lost', 209, 8);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (24, 'Drift Away', 195, 8);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (25, 'Night Bus', 253, 9);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (26, 'Last Stop', 291, 9);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (27, 'City Hum', 151, 9);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (28, 'Blue Velvet', 173, 10);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (29, 'Candlelight', 269, 10);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (30, 'Stay Awhile', 226, 10);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (31, 'Late Set', 295, 11);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (32, 'Smoke Rings', 311, 11);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (33, 'Brass Moon', 258, 11);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (34, 'First Light', 256, 12);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (35, 'New Money', 183, 12);
INSERT INTO Track_T (Track_ID, Title, Duration, Album_ID) VALUES (36, 'Day One', 174, 12);

-- Playlist_T
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (1, 'Workout Mix', DATE '2024-03-01', 1);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (2, 'Late Night Drive', DATE '2025-01-05', 1);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (3, 'Chill Vibes', DATE '2024-06-10', 2);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (4, 'Study Session', DATE '2024-09-15', 3);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (5, 'Family Road Trip', DATE '2024-12-20', 4);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (6, 'Afro Party', DATE '2025-02-14', 5);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (7, 'Rock Out', DATE '2025-04-22', 6);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (8, 'Focus Beats', DATE '2025-07-01', 7);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (9, 'Weekend Hits', DATE '2025-10-11', 8);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (10, 'Rainy Day', DATE '2026-02-03', 9);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (11, 'New Finds', DATE '2026-05-09', 10);
INSERT INTO Playlist_T (Playlist_ID, Playlist_Name, Creation_Date, Listener_ID) VALUES (12, 'Throwbacks', DATE '2025-11-30', 8);

-- Playlist_Track_T (Date_Added is on or after the playlist Creation_Date)
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (1, 23, DATE '2025-06-01', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (1, 31, DATE '2026-09-17', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (1, 30, DATE '2025-10-29', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (1, 35, DATE '2026-06-03', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (2, 16, DATE '2025-03-28', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (2, 6, DATE '2025-09-14', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (2, 35, DATE '2026-05-21', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (3, 3, DATE '2024-06-28', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (3, 6, DATE '2025-10-01', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (3, 24, DATE '2025-06-30', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (3, 15, DATE '2024-10-20', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (4, 7, DATE '2024-11-11', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (4, 10, DATE '2025-11-15', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (4, 5, DATE '2025-09-25', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (5, 35, DATE '2026-05-01', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (5, 31, DATE '2026-08-30', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (5, 5, DATE '2025-10-25', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (6, 15, DATE '2025-03-18', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (6, 13, DATE '2025-04-12', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (6, 17, DATE '2025-03-05', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (6, 30, DATE '2025-10-11', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (7, 1, DATE '2025-05-24', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (7, 12, DATE '2025-12-02', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (7, 19, DATE '2026-03-25', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (7, 27, DATE '2026-08-02', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (7, 31, DATE '2026-10-06', 5);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (8, 20, DATE '2026-04-06', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (8, 11, DATE '2026-01-02', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (8, 8, DATE '2025-07-17', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (9, 19, DATE '2026-03-28', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (9, 16, DATE '2025-11-02', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (9, 27, DATE '2026-08-24', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (9, 3, DATE '2025-10-16', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (10, 13, DATE '2026-02-24', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (10, 33, DATE '2026-09-26', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (10, 20, DATE '2026-03-26', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (10, 2, DATE '2026-03-17', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (10, 19, DATE '2026-05-02', 5);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (11, 30, DATE '2026-05-14', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (11, 11, DATE '2026-06-11', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (11, 8, DATE '2026-05-12', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (11, 23, DATE '2026-06-13', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (11, 9, DATE '2026-05-27', 5);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (12, 15, DATE '2026-01-17', 1);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (12, 29, DATE '2026-01-11', 2);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (12, 3, DATE '2026-01-26', 3);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (12, 23, DATE '2026-01-05', 4);
INSERT INTO Playlist_Track_T (Playlist_ID, Track_ID, Date_Added, Track_Order) VALUES (12, 31, DATE '2026-08-11', 5);

-- Stream_History_T (Seconds_Played under 30 does not count toward payouts)
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (1, TIMESTAMP '2026-01-24 08:22:20', 8, 30, 226);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (2, TIMESTAMP '2026-02-10 16:16:25', 4, 5, 49);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (3, TIMESTAMP '2026-02-14 22:54:32', 3, 4, 7);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (4, TIMESTAMP '2026-02-28 20:30:05', 6, 15, 163);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (5, TIMESTAMP '2026-03-28 04:46:00', 9, 1, 187);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (6, TIMESTAMP '2026-03-30 22:24:40', 2, 21, 293);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (7, TIMESTAMP '2026-04-02 23:14:29', 9, 7, 268);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (8, TIMESTAMP '2026-04-07 01:27:07', 8, 4, 234);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (9, TIMESTAMP '2026-04-09 17:11:47', 5, 5, 173);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (10, TIMESTAMP '2026-04-10 04:35:54', 1, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (11, TIMESTAMP '2026-04-20 20:51:00', 9, 1, 187);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (12, TIMESTAMP '2026-04-20 23:59:02', 6, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (13, TIMESTAMP '2026-04-25 12:36:33', 9, 9, 163);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (14, TIMESTAMP '2026-04-26 01:01:35', 4, 19, 12);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (15, TIMESTAMP '2026-05-04 10:26:05', 3, 1, 148);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (16, TIMESTAMP '2026-05-11 23:50:20', 10, 14, 233);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (17, TIMESTAMP '2026-05-18 17:17:45', 9, 28, 7);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (18, TIMESTAMP '2026-05-20 04:06:57', 1, 3, 154);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (19, TIMESTAMP '2026-05-20 04:51:28', 2, 5, 173);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (20, TIMESTAMP '2026-05-26 01:03:20', 8, 15, 209);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (21, TIMESTAMP '2026-05-28 10:19:21', 7, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (22, TIMESTAMP '2026-06-04 05:09:33', 6, 20, 118);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (23, TIMESTAMP '2026-06-07 23:57:28', 10, 2, 229);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (24, TIMESTAMP '2026-06-08 01:25:14', 7, 28, 19);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (25, TIMESTAMP '2026-06-10 17:21:51', 2, 9, 200);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (26, TIMESTAMP '2026-06-22 07:09:39', 4, 19, 289);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (27, TIMESTAMP '2026-07-01 00:06:05', 3, 3, 154);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (28, TIMESTAMP '2026-07-01 10:27:45', 4, 4, 234);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (29, TIMESTAMP '2026-07-04 03:31:28', 5, 27, 151);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (30, TIMESTAMP '2026-07-07 03:43:49', 2, 18, 175);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (31, TIMESTAMP '2026-07-07 09:12:45', 5, 21, 145);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (32, TIMESTAMP '2026-07-14 05:56:17', 9, 27, 151);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (33, TIMESTAMP '2026-07-18 15:16:26', 3, 25, 253);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (34, TIMESTAMP '2026-07-30 13:29:49', 1, 4, 234);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (35, TIMESTAMP '2026-08-02 06:13:33', 9, 23, 14);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (36, TIMESTAMP '2026-08-03 05:03:10', 6, 27, 136);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (37, TIMESTAMP '2026-08-07 11:19:08', 9, 31, 295);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (38, TIMESTAMP '2026-08-09 08:52:35', 2, 3, 63);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (39, TIMESTAMP '2026-08-11 05:37:52', 8, 33, 62);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (40, TIMESTAMP '2026-08-13 01:07:37', 8, 29, 155);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (41, TIMESTAMP '2026-08-15 05:40:42', 8, 2, 229);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (42, TIMESTAMP '2026-08-17 11:15:03', 3, 22, 268);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (43, TIMESTAMP '2026-08-20 13:33:06', 1, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (44, TIMESTAMP '2026-08-25 10:18:56', 2, 25, 61);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (45, TIMESTAMP '2026-08-28 04:10:20', 5, 26, 291);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (46, TIMESTAMP '2026-08-28 16:24:13', 2, 14, 233);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (47, TIMESTAMP '2026-08-30 08:03:12', 2, 30, 226);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (48, TIMESTAMP '2026-09-05 03:12:11', 8, 33, 258);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (49, TIMESTAMP '2026-09-05 04:14:12', 4, 25, 253);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (50, TIMESTAMP '2026-09-06 06:09:49', 8, 20, 51);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (51, TIMESTAMP '2026-09-07 21:04:32', 6, 33, 10);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (52, TIMESTAMP '2026-09-14 06:40:47', 8, 24, 195);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (53, TIMESTAMP '2026-09-17 00:04:17', 4, 31, 295);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (54, TIMESTAMP '2026-09-17 02:43:58', 10, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (55, TIMESTAMP '2026-09-17 11:36:52', 8, 31, 295);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (56, TIMESTAMP '2026-09-19 17:05:34', 5, 21, 293);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (57, TIMESTAMP '2026-09-20 04:40:13', 4, 34, 256);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (58, TIMESTAMP '2026-09-20 22:53:32', 9, 15, 209);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (59, TIMESTAMP '2026-09-21 07:50:24', 2, 31, 152);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (60, TIMESTAMP '2026-09-24 03:16:58', 1, 26, 291);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (61, TIMESTAMP '2026-09-25 11:38:00', 7, 1, 187);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (62, TIMESTAMP '2026-09-28 05:37:20', 1, 33, 258);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (63, TIMESTAMP '2026-10-03 02:58:28', 5, 35, 183);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (64, TIMESTAMP '2026-10-03 05:15:25', 5, 27, 122);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (65, TIMESTAMP '2026-10-04 08:03:56', 10, 31, 295);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (66, TIMESTAMP '2026-10-05 04:42:17', 7, 1, 187);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (67, TIMESTAMP '2026-10-07 05:07:43', 7, 33, 258);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (68, TIMESTAMP '2026-10-09 15:11:14', 5, 27, 146);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (69, TIMESTAMP '2026-10-10 03:31:28', 4, 30, 226);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (70, TIMESTAMP '2026-10-11 08:53:21', 7, 5, 161);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (71, TIMESTAMP '2026-10-14 23:56:12', 9, 10, 193);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (72, TIMESTAMP '2026-10-15 06:12:36', 4, 1, 134);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (73, TIMESTAMP '2026-10-17 19:22:17', 4, 22, 268);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (74, TIMESTAMP '2026-10-18 04:54:09', 2, 31, 295);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (75, TIMESTAMP '2026-10-26 03:36:35', 10, 8, 203);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (76, TIMESTAMP '2026-10-29 08:27:23', 5, 15, 209);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (77, TIMESTAMP '2026-11-04 18:06:33', 9, 29, 19);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (78, TIMESTAMP '2026-11-04 22:28:30', 4, 29, 269);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (79, TIMESTAMP '2026-11-06 07:52:21', 3, 9, 200);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (80, TIMESTAMP '2026-11-07 20:30:44', 3, 31, 23);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (81, TIMESTAMP '2026-10-18 13:02:10', 9, 34, 33);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (82, TIMESTAMP '2026-10-18 13:03:10', 9, 34, 31);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (83, TIMESTAMP '2026-10-18 13:04:10', 9, 34, 34);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (84, TIMESTAMP '2026-10-18 13:05:10', 9, 34, 32);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (85, TIMESTAMP '2026-10-18 13:06:10', 9, 34, 31);
INSERT INTO Stream_History_T (Stream_ID, Stream_Timestamp, Listener_ID, Track_ID, Seconds_Played) VALUES (86, TIMESTAMP '2026-10-18 13:07:10', 9, 34, 35);

-- Artist_Follower_T
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (1, 11, DATE '2025-09-08');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (2, 12, DATE '2026-03-30');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (2, 16, DATE '2026-10-12');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (3, 11, DATE '2025-12-22');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (3, 16, DATE '2025-08-12');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (4, 11, DATE '2025-07-02');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (4, 13, DATE '2025-11-07');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (4, 15, DATE '2025-03-19');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (5, 12, DATE '2025-08-31');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (5, 13, DATE '2026-09-06');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (5, 14, DATE '2025-11-26');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (5, 16, DATE '2025-09-06');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (6, 12, DATE '2025-10-16');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (6, 14, DATE '2026-06-19');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (6, 17, DATE '2026-08-19');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (7, 11, DATE '2026-06-27');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (7, 15, DATE '2025-07-19');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (7, 17, DATE '2026-10-03');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (8, 11, DATE '2025-11-20');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (8, 12, DATE '2026-05-31');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (8, 14, DATE '2026-04-28');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (8, 16, DATE '2026-03-23');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (9, 13, DATE '2026-04-05');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (9, 16, DATE '2026-10-18');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (9, 17, DATE '2026-07-09');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (10, 11, DATE '2026-10-07');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (10, 16, DATE '2026-08-24');
INSERT INTO Artist_Follower_T (Listener_ID, Artist_ID, Follow_Date) VALUES (10, 17, DATE '2026-10-11');

-- Artist_Payout_T (Approved_By NULL = not yet approved)
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (1, 390.38, DATE '2026-07-31', 'Bank Transfer', 11, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (2, 72.95, DATE '2026-08-31', 'Bank Transfer', 11, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (3, 336.56, DATE '2026-09-30', 'Bank Transfer', 11, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (4, 472.71, DATE '2026-07-31', 'PayPal', 12, 18);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (5, 375.44, DATE '2026-08-31', 'PayPal', 12, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (6, 148.78, DATE '2026-09-30', 'PayPal', 12, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (7, 44.74, DATE '2026-07-31', 'Check', 13, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (8, 308.30, DATE '2026-08-31', 'Check', 13, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (9, 105.16, DATE '2026-09-30', 'Check', 13, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (10, 384.46, DATE '2026-07-31', 'Bank Transfer', 14, 18);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (11, 329.71, DATE '2026-08-31', 'Bank Transfer', 14, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (12, 331.87, DATE '2026-09-30', 'Bank Transfer', 14, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (13, 36.73, DATE '2026-07-31', 'PayPal', 15, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (14, 45.33, DATE '2026-08-31', 'PayPal', 15, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (15, 162.29, DATE '2026-09-30', 'PayPal', 15, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (16, 366.87, DATE '2026-07-31', 'Bank Transfer', 16, NULL);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (17, 142.96, DATE '2026-08-31', 'Bank Transfer', 16, 19);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (18, 184.00, DATE '2026-09-30', 'Bank Transfer', 16, 18);
INSERT INTO Artist_Payout_T (Payout_ID, Amount, Payout_Date, Payment_Method, Artist_ID, Approved_By) VALUES (19, 290.44, DATE '2026-09-30', 'PayPal', 17, 19);

-- Subscription_Payment_T (monthly payments from paying listeners)
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (1, 9.99, DATE '2026-07-01', 'Credit Card', 1);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (2, 4.99, DATE '2026-07-01', 'Debit Card', 3);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (3, 14.99, DATE '2026-07-01', 'Credit Card', 4);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (4, 9.99, DATE '2026-07-01', 'PayPal', 5);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (5, 4.99, DATE '2026-07-01', 'Debit Card', 7);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (6, 9.99, DATE '2026-07-01', 'Credit Card', 8);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (7, 14.99, DATE '2026-07-01', 'PayPal', 10);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (8, 9.99, DATE '2026-08-01', 'Credit Card', 1);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (9, 4.99, DATE '2026-08-01', 'Debit Card', 3);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (10, 14.99, DATE '2026-08-01', 'Credit Card', 4);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (11, 9.99, DATE '2026-08-01', 'PayPal', 5);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (12, 4.99, DATE '2026-08-01', 'Debit Card', 7);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (13, 9.99, DATE '2026-08-01', 'Credit Card', 8);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (14, 14.99, DATE '2026-08-01', 'PayPal', 10);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (15, 9.99, DATE '2026-09-01', 'Credit Card', 1);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (16, 4.99, DATE '2026-09-01', 'Debit Card', 3);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (17, 14.99, DATE '2026-09-01', 'Credit Card', 4);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (18, 9.99, DATE '2026-09-01', 'PayPal', 5);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (19, 4.99, DATE '2026-09-01', 'Debit Card', 7);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (20, 14.99, DATE '2026-09-01', 'PayPal', 10);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (21, 9.99, DATE '2026-10-01', 'Credit Card', 1);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (22, 4.99, DATE '2026-10-01', 'Debit Card', 3);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (23, 14.99, DATE '2026-10-01', 'Credit Card', 4);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (24, 9.99, DATE '2026-10-01', 'PayPal', 5);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (25, 4.99, DATE '2026-10-01', 'Debit Card', 7);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (26, 14.99, DATE '2026-10-01', 'PayPal', 10);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (27, 9.99, DATE '2026-11-01', 'Credit Card', 1);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (28, 4.99, DATE '2026-11-01', 'Debit Card', 3);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (29, 14.99, DATE '2026-11-01', 'Credit Card', 4);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (30, 9.99, DATE '2026-11-01', 'PayPal', 5);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (31, 4.99, DATE '2026-11-01', 'Debit Card', 7);
INSERT INTO Subscription_Payment_T (Payment_ID, Amount, Payment_Date, Payment_Method, Listener_ID) VALUES (32, 14.99, DATE '2026-11-01', 'PayPal', 10);

COMMIT;


-- ==========================================================================
-- SECTION 5: ANALYTICAL SELECT QUERIES
-- ==========================================================================

-- Query 1: Which Hip Hop tracks came out since 2025? (unbiased discovery)
-- Sorted by release date and title, NOT by stream count, so new and small
-- artists show up next to popular ones.
SELECT t.Track_ID,
       t.Title        AS Track_Title,
       ar.Stage_Name  AS Artist,
       al.Title       AS Album,
       g.Genre_Name,
       al.Release_Date,
       t.Duration     AS Duration_Seconds
FROM Track_T t
JOIN Album_T al        ON al.Album_ID   = t.Album_ID
JOIN Artist_T ar       ON ar.Account_ID = al.Artist_ID
JOIN Album_Genre_T ag  ON ag.Album_ID   = al.Album_ID
JOIN Genre_T g         ON g.Genre_ID    = ag.Genre_ID
WHERE g.Genre_Name = 'Hip Hop'
  AND al.Release_Date >= DATE '2025-01-01'
ORDER BY al.Release_Date DESC, t.Title;


-- Query 2: How many valid streams does each artist have, and what do they earn?
-- A stream is valid when Seconds_Played is 30 or more.
-- LEFT JOIN keeps artists with zero streams. Example rate: $0.004 per stream.
SELECT ar.Account_ID      AS Artist_ID,
       ar.Stage_Name,
       COUNT(s.Stream_ID) AS Total_Plays,
       COUNT(CASE WHEN s.Seconds_Played >= 30 THEN 1 END) AS Valid_Streams,
       ROUND(COUNT(CASE WHEN s.Seconds_Played >= 30 THEN 1 END) * 0.004, 3) AS Est_Payout
FROM Artist_T ar
LEFT JOIN Album_T al         ON al.Artist_ID = ar.Account_ID
LEFT JOIN Track_T t          ON t.Album_ID   = al.Album_ID
LEFT JOIN Stream_History_T s ON s.Track_ID   = t.Track_ID
GROUP BY ar.Account_ID, ar.Stage_Name
ORDER BY Valid_Streams DESC;


-- Query 3: What tracks are in a listener's playlists, in order?
SELECT p.Playlist_Name,
       pt.Track_Order,
       t.Title        AS Track_Title,
       ar.Stage_Name  AS Artist,
       pt.Date_Added
FROM Playlist_T p
JOIN Playlist_Track_T pt ON pt.Playlist_ID = p.Playlist_ID
JOIN Track_T t           ON t.Track_ID     = pt.Track_ID
JOIN Album_T al          ON al.Album_ID    = t.Album_ID
JOIN Artist_T ar         ON ar.Account_ID  = al.Artist_ID
WHERE p.Listener_ID = 1
ORDER BY p.Playlist_Name, pt.Track_Order;


-- Query 4: Which artists does a listener follow?
SELECT ar.Stage_Name,
       ar.Verified_Status,
       af.Follow_Date
FROM Artist_Follower_T af
JOIN Artist_T ar ON ar.Account_ID = af.Artist_ID
WHERE af.Listener_ID = 1
ORDER BY af.Follow_Date;


-- Query 5: What is the payout history for an artist, and who approved it?
SELECT ap.Payout_ID,
       ap.Payout_Date,
       ap.Amount,
       ap.Payment_Method,
       NVL(acc.Name, 'Pending approval') AS Approved_By
FROM Artist_Payout_T ap
LEFT JOIN Account_T acc ON acc.Account_ID = ap.Approved_By
WHERE ap.Artist_ID = 11
ORDER BY ap.Payout_Date DESC;


-- Query 6: How much subscription revenue does each plan bring in?
SELECT l.Subscription_Type,
       COUNT(DISTINCT sp.Listener_ID) AS Paying_Listeners,
       COUNT(sp.Payment_ID)           AS Payments,
       SUM(sp.Amount)                 AS Total_Revenue,
       ROUND(AVG(sp.Amount), 2)       AS Avg_Payment
FROM Subscription_Payment_T sp
JOIN Listener_T l ON l.Account_ID = sp.Listener_ID
GROUP BY l.Subscription_Type
ORDER BY Total_Revenue DESC;


-- Query 7: What are the top 10 tracks by valid streams?
SELECT t.Title            AS Track_Title,
       ar.Stage_Name      AS Artist,
       COUNT(s.Stream_ID) AS Valid_Streams,
       ROUND(SUM(s.Seconds_Played) / 60, 1) AS Minutes_Played
FROM Stream_History_T s
JOIN Track_T t   ON t.Track_ID    = s.Track_ID
JOIN Album_T al  ON al.Album_ID   = t.Album_ID
JOIN Artist_T ar ON ar.Account_ID = al.Artist_ID
WHERE s.Seconds_Played >= 30
GROUP BY t.Title, ar.Stage_Name
ORDER BY Valid_Streams DESC, Minutes_Played DESC
FETCH FIRST 10 ROWS ONLY;


-- Query 8: Which genres get the most listening?
-- An album with two genres counts under both.
SELECT g.Genre_Name,
       COUNT(s.Stream_ID)            AS Valid_Streams,
       COUNT(DISTINCT s.Listener_ID) AS Listeners,
       ROUND(SUM(s.Seconds_Played) / 60, 1) AS Minutes_Played
FROM Genre_T g
JOIN Album_Genre_T ag   ON ag.Genre_ID = g.Genre_ID
JOIN Track_T t          ON t.Album_ID  = ag.Album_ID
JOIN Stream_History_T s ON s.Track_ID  = t.Track_ID
WHERE s.Seconds_Played >= 30
GROUP BY g.Genre_Name
ORDER BY Valid_Streams DESC;


-- Query 9: Is anyone replaying the same track over and over in one day?
-- Flags a listener who played one track 5 or more times in a single day,
-- so an admin can review it before the payout is approved.
SELECT acc.Name                    AS Listener,
       t.Title                     AS Track_Title,
       ar.Stage_Name               AS Artist,
       TRUNC(s.Stream_Timestamp)   AS Play_Day,
       COUNT(*)                    AS Plays_That_Day,
       ROUND(AVG(s.Seconds_Played)) AS Avg_Seconds
FROM Stream_History_T s
JOIN Account_T acc ON acc.Account_ID = s.Listener_ID
JOIN Track_T t     ON t.Track_ID     = s.Track_ID
JOIN Album_T al    ON al.Album_ID    = t.Album_ID
JOIN Artist_T ar   ON ar.Account_ID  = al.Artist_ID
GROUP BY acc.Name, t.Title, ar.Stage_Name, TRUNC(s.Stream_Timestamp)
HAVING COUNT(*) >= 5
ORDER BY Plays_That_Day DESC;


-- ==========================================================================
-- SECTION 6: TARGETED UPDATE STATEMENTS
-- Each UPDATE is followed by a SELECT that shows the changed rows.
-- ==========================================================================

-- Update 1: Verify unverified artists who have 4 or more followers.
UPDATE Artist_T
SET Verified_Status = 'Y'
WHERE Verified_Status = 'N'
  AND Account_ID IN (SELECT Artist_ID
                     FROM Artist_Follower_T
                     GROUP BY Artist_ID
                     HAVING COUNT(*) >= 4);

SELECT Account_ID, Stage_Name, Verified_Status
FROM Artist_T
ORDER BY Account_ID;


-- Update 2: Move paid listeners back to Free if they have not paid
-- since October 1, 2026.
UPDATE Listener_T
SET Subscription_Type = 'Free'
WHERE Subscription_Type <> 'Free'
  AND Account_ID NOT IN (SELECT Listener_ID
                         FROM Subscription_Payment_T
                         WHERE Payment_Date >= DATE '2026-10-01');

SELECT l.Account_ID, a.Name, l.Subscription_Type
FROM Listener_T l
JOIN Account_T a ON a.Account_ID = l.Account_ID
ORDER BY l.Account_ID;

COMMIT;


-- ==========================================================================
-- SECTION 7: SECURITY
-- ==========================================================================

-- Data classification (PII and financial columns)
COMMENT ON COLUMN Account_T.Name   IS 'Restricted/PII - encryption candidate';
COMMENT ON COLUMN Account_T.Email  IS 'Restricted/PII - encryption candidate';
COMMENT ON COLUMN Artist_Payout_T.Amount IS 'Confidential';
COMMENT ON COLUMN Subscription_Payment_T.Amount IS 'Confidential';
COMMENT ON COLUMN Artist_T.Stage_Name    IS 'Public';
COMMENT ON COLUMN Listener_T.Subscription_Type IS 'Internal';

-- Views that hide PII. Other roles read these instead of Account_T.
CREATE OR REPLACE VIEW Artist_Public_V AS
SELECT Account_ID, Stage_Name, Bio, Verified_Status
FROM Artist_T;

CREATE OR REPLACE VIEW Artist_Stream_Count_V AS
SELECT al.Artist_ID,
       COUNT(CASE WHEN s.Seconds_Played >= 30 THEN 1 END) AS Valid_Streams
FROM Album_T al
JOIN Track_T t ON t.Album_ID = al.Album_ID
LEFT JOIN Stream_History_T s ON s.Track_ID = t.Track_ID
GROUP BY al.Artist_ID;

-- Analysts see who is a listener and what plan they are on, but no name or email.
CREATE OR REPLACE VIEW Listener_Analytics_V AS
SELECT l.Account_ID, l.Subscription_Type, a.Join_Date, a.Account_Status
FROM Listener_T l
JOIN Account_T a ON a.Account_ID = l.Account_ID;

-- --------------------------------------------------------------------------
-- Roles and grants (our Authorization Matrix in SQL).
-- These lines are commented out because CREATE ROLE needs the DBA privilege,
-- which a student account may not have, and running it twice gives an error.
-- A DBA would remove the comment marks and run this block one time.
--
-- Admin   = Admin_Role
-- Analyst = Analyst_Role
-- User    = Listener_Role and Artist_Role (the two kinds of platform users)
-- --------------------------------------------------------------------------

-- CREATE ROLE Admin_Role;
-- CREATE ROLE Analyst_Role;
-- CREATE ROLE Listener_Role;
-- CREATE ROLE Artist_Role;

-- Admin: manages accounts, verifies artists, approves payouts
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Account_T TO Admin_Role;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Listener_T TO Admin_Role;
-- GRANT SELECT, INSERT, DELETE ON Artist_T TO Admin_Role;
-- GRANT UPDATE (Verified_Status) ON Artist_T TO Admin_Role;
-- GRANT SELECT, INSERT, UPDATE ON Artist_Payout_T TO Admin_Role;
-- GRANT SELECT ON Subscription_Payment_T TO Admin_Role;
-- GRANT SELECT ON Stream_History_T TO Admin_Role;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Genre_T TO Admin_Role;

-- Analyst: read only, and no access to names or emails in Account_T
-- GRANT SELECT ON Listener_Analytics_V TO Analyst_Role;
-- GRANT SELECT ON Artist_Public_V TO Analyst_Role;
-- GRANT SELECT ON Artist_Stream_Count_V TO Analyst_Role;
-- GRANT SELECT ON Album_T TO Analyst_Role;
-- GRANT SELECT ON Album_Genre_T TO Analyst_Role;
-- GRANT SELECT ON Genre_T TO Analyst_Role;
-- GRANT SELECT ON Track_T TO Analyst_Role;
-- GRANT SELECT ON Stream_History_T TO Analyst_Role;
-- GRANT SELECT ON Artist_Payout_T TO Analyst_Role;
-- GRANT SELECT ON Subscription_Payment_T TO Analyst_Role;

-- User (Listener): browse music, manage own playlists and follows, stream
-- GRANT SELECT ON Album_T TO Listener_Role;
-- GRANT SELECT ON Album_Genre_T TO Listener_Role;
-- GRANT SELECT ON Genre_T TO Listener_Role;
-- GRANT SELECT ON Track_T TO Listener_Role;
-- GRANT SELECT ON Artist_Public_V TO Listener_Role;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Playlist_T TO Listener_Role;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Playlist_Track_T TO Listener_Role;
-- GRANT SELECT, INSERT, DELETE ON Artist_Follower_T TO Listener_Role;
-- GRANT SELECT, INSERT ON Stream_History_T TO Listener_Role;
-- GRANT SELECT, INSERT ON Subscription_Payment_T TO Listener_Role;

-- User (Artist): manage own albums and tracks, edit bio, see payouts
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Album_T TO Artist_Role;
-- GRANT SELECT, INSERT, DELETE ON Album_Genre_T TO Artist_Role;
-- GRANT SELECT ON Genre_T TO Artist_Role;
-- GRANT SELECT, INSERT, UPDATE, DELETE ON Track_T TO Artist_Role;
-- GRANT UPDATE (Bio) ON Artist_T TO Artist_Role;
-- GRANT SELECT ON Artist_Payout_T TO Artist_Role;
-- GRANT SELECT ON Artist_Stream_Count_V TO Artist_Role;


-- ==========================================================================
-- SECTION 8: TRIGGERS (optional, run last)
-- These add two date rules that a CHECK constraint cannot do in Oracle.
-- The "/" must stay on its own line. If your SQL tool does not support
-- PL/SQL, delete this section. Nothing above depends on it.
-- ==========================================================================

CREATE OR REPLACE TRIGGER Account_JoinDate_TRG
BEFORE INSERT OR UPDATE OF Join_Date ON Account_T
FOR EACH ROW
BEGIN
    IF :NEW.Join_Date > SYSDATE THEN
        RAISE_APPLICATION_ERROR(-20001, 'Join_Date cannot be in the future.');
    END IF;
END;
/

CREATE OR REPLACE TRIGGER Playlist_Track_Date_TRG
BEFORE INSERT OR UPDATE OF Date_Added ON Playlist_Track_T
FOR EACH ROW
DECLARE
    v_created DATE;
BEGIN
    SELECT Creation_Date INTO v_created
    FROM Playlist_T
    WHERE Playlist_ID = :NEW.Playlist_ID;

    IF :NEW.Date_Added < v_created THEN
        RAISE_APPLICATION_ERROR(-20002, 'Date_Added cannot be before the playlist was created.');
    END IF;
END;
/

-- ==========================================================================
-- END OF SCRIPT
-- ==========================================================================


-- ==========================================================================
-- END OF SCRIPT
-- ==========================================================================
