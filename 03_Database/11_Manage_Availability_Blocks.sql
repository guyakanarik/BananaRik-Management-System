USE BananaRik;
GO

CREATE OR ALTER PROCEDURE dbo.usp_AddAvailabilityBlock
    @cabin_id INT,
    @start_date DATE,
    @end_date DATE,
    @reason NVARCHAR(100),
    @notes NVARCHAR(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @start_date IS NULL
        OR @end_date IS NULL
        OR @end_date <= @start_date
        OR @start_date < CAST(GETDATE() AS DATE)
        THROW 50050, N'טווח תאריכים לא תקין', 1;

    IF NULLIF(LTRIM(RTRIM(@reason)), N'') IS NULL
        THROW 50051, N'יש להזין סיבת חסימה', 1;

    BEGIN TRY

        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50052, N'לא ניתן לבצע חסימה כרגע', 1;

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.Cabins
            WHERE cabin_id = @cabin_id
                AND is_active = 1
        )
            THROW 50053, N'הבקתה אינה פעילה או אינה קיימת', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.Reservations AS r
            INNER JOIN dbo.ReservationCabins AS rc
                ON r.reservation_id = rc.reservation_id
            WHERE rc.cabin_id = @cabin_id
                AND r.status IN
                    ('Pending', 'Confirmed', 'Completed')
                AND r.check_in < @end_date
                AND r.check_out > @start_date
        )
            THROW 50054, N'קיימת הזמנה לבקתה בתאריכים שנבחרו', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.AvailabilityBlocks
            WHERE cabin_id = @cabin_id
                AND start_date < @end_date
                AND end_date > @start_date
        )
            THROW 50055, N'קיימת חסימה חופפת לבקתה', 1;

        INSERT INTO dbo.AvailabilityBlocks
        (
            cabin_id,
            start_date,
            end_date,
            reason,
            notes
        )
        VALUES
        (
            @cabin_id,
            @start_date,
            @end_date,
            @reason,
            @notes
        );

        DECLARE @new_block_id INT = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT @new_block_id AS block_id;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH;
END;
GO


CREATE OR ALTER PROCEDURE dbo.usp_ReleaseAvailabilityBlock
    @block_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY

        BEGIN TRANSACTION;

        DECLARE @lock_result INT;
        DECLARE @today DATE = CAST(GETDATE() AS DATE);

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50052, N'לא ניתן לשחרר חסימה כרגע', 1;

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.AvailabilityBlocks
            WHERE block_id = @block_id
                AND end_date > @today
        )
            THROW 50056, N'החסימה אינה קיימת או שכבר הסתיימה', 1;

        IF EXISTS
        (
            SELECT 1
            FROM dbo.AvailabilityBlocks
            WHERE block_id = @block_id
                AND start_date < @today
        )
        BEGIN

            UPDATE dbo.AvailabilityBlocks
            SET end_date = @today
            WHERE block_id = @block_id;

        END
        ELSE
        BEGIN

            DELETE FROM dbo.AvailabilityBlocks
            WHERE block_id = @block_id;

        END;

        COMMIT TRANSACTION;

        SELECT @block_id AS released_block_id;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH;
END;
GO