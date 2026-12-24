USE BananaRik;
GO

BEGIN TRY

    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1
        FROM dbo.Reservations
        WHERE reservation_id = 14
          AND status = 'Confirmed'
    )
        THROW 50031, N'הזמנת הבדיקה אינה במצב המתאים', 1;

    UPDATE dbo.Reservations
    SET status = 'Pending'
    WHERE reservation_id = 14;

    EXEC dbo.usp_ConfirmReservation
        @reservation_id = 14;

    SELECT
        N'לאחר אישור ההזמנה' AS test_stage,
        *
    FROM dbo.CleaningTasks
    WHERE reservation_id = 14;

    EXEC dbo.usp_CancelReservation
        @reservation_id = 14;

    SELECT
        N'לאחר ביטול ההזמנה' AS test_stage,
        *
    FROM dbo.CleaningTasks
    WHERE reservation_id = 14;

    ROLLBACK TRANSACTION;

    SELECT reservation_id, status
    FROM dbo.Reservations
    WHERE reservation_id = 14;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;