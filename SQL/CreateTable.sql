SELECT DB_NAME() AS current_database;

IF OBJECT_ID('dbo.user_events_staging', 'U') IS NOT NULL
    DROP TABLE dbo.user_events_staging;

CREATE TABLE dbo.user_events_staging (
    event_id INT,
    user_id INT,
    event_type NVARCHAR(50),
    event_date DATETIME2,
    product_id INT,
    amount FLOAT,
    traffic_source NVARCHAR(50)
);

BULK INSERT dbo.user_events_staging
FROM '/tmp/user_events.csv'
WITH (
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    TABLOCK
);
-- Verify row count and check sample/NULLs
SELECT COUNT(*) AS total_rows FROM dbo.user_events_staging;
SELECT TOP 10 * FROM dbo.user_events_staging;