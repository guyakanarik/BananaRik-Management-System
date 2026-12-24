USE BananaRik;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SavePricing
    @period_name NVARCHAR(50),
    @start_date DATE,
    @end_date DATE,
    @rate_type VARCHAR(20),
    @nightly_price DECIMAL(10,2),
    @pricing_id INT = NULL
AS
BEGIN

    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @start_date IS NULL
        OR @end_date IS NULL
        OR @end_date < @start_date
        THROW 50040, N'טווח תאריכים לא תקין', 1;

    IF @nightly_price IS NULL OR @nightly_price <= 0
        THROW 50041, N'יש להזין מחיר גדול מאפס', 1;

    IF @period_name IS NULL
        OR LTRIM(RTRIM(@period_name)) = N''
        THROW 50042, N'יש להזין שם לתעריף', 1;

    DECLARE @day_type VARCHAR(20);
    DECLARE @priority INT;

    IF @rate_type = 'Weekday'
    BEGIN
        SET @day_type = 'Weekday';
        SET @priority = 1;
    END
    ELSE IF @rate_type = 'Weekend'
    BEGIN
        SET @day_type = 'Weekend';
        SET @priority = 2;
    END
    ELSE IF @rate_type = 'Season'
    BEGIN
        SET @day_type = 'All';
        SET @priority = 3;
    END
    ELSE IF @rate_type = 'Holiday'
    BEGIN
        SET @day_type = 'All';
        SET @priority = 4;
    END
    ELSE
        THROW 50043, N'סוג תעריף לא תקין', 1;

    BEGIN TRY

        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50044, N'לא ניתן לעדכן מחיר כרגע', 1;

        IF EXISTS (
            SELECT 1
            FROM dbo.Pricing
            WHERE priority = @priority
                AND start_date <= @end_date
                AND end_date >= @start_date
                AND (
                    @pricing_id IS NULL
                    OR pricing_id <> @pricing_id
                )
        )
            THROW 50045, N'קיים תעריף מאותו סוג בתקופה זו', 1;

        IF @pricing_id IS NULL
        BEGIN

            INSERT INTO dbo.Pricing
            (
                period_name,
                start_date,
                end_date,
                day_type,
                nightly_price,
                priority
            )
            VALUES
            (
                @period_name,
                @start_date,
                @end_date,
                @day_type,
                @nightly_price,
                @priority
            );

            SET @pricing_id = SCOPE_IDENTITY();

        END
        ELSE
        BEGIN

            UPDATE dbo.Pricing
            SET period_name = @period_name,
                start_date = @start_date,
                end_date = @end_date,
                day_type = @day_type,
                nightly_price = @nightly_price,
                priority = @priority
            WHERE pricing_id = @pricing_id;

            IF @@ROWCOUNT = 0
                THROW 50046, N'התעריף לא נמצא', 1;

        END;

        COMMIT TRANSACTION;

        SELECT *
        FROM dbo.Pricing
        WHERE pricing_id = @pricing_id;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH;

END;
GO