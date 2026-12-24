USE BananaRik;
GO

ALTER PROCEDURE dbo.usp_CompleteCleaningTask
    @cleaning_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY

        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50006, N'לא ניתן לעדכן כרגע', 1;

        IF EXISTS (
            SELECT 1
            FROM dbo.CleaningTasks AS ct
            INNER JOIN dbo.Reservations AS r
                ON ct.reservation_id = r.reservation_id
            WHERE ct.cleaning_id = @cleaning_id
                AND ct.status = 'Pending'
                AND r.check_out > CAST(GETDATE() AS DATE)
        )
        BEGIN
            THROW 50084,
                N'טרם הגיע תאריך יציאת האורחים',
                1;
        END;

        UPDATE dbo.CleaningTasks
        SET
            status = 'Completed',
            completed_at = GETDATE()
        WHERE cleaning_id = @cleaning_id
            AND status = 'Pending';

        IF @@ROWCOUNT = 0
            THROW 50018,
                N'לא ניתן לעדכן את משימת הניקיון',
                1;

        COMMIT TRANSACTION;

        SELECT
            cleaning_id,
            cabin_id,
            status,
            completed_at
        FROM dbo.CleaningTasks
        WHERE cleaning_id = @cleaning_id;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH;
END;
GO