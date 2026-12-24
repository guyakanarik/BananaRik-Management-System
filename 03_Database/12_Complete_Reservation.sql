USE BananaRik;
GO

CREATE OR ALTER PROCEDURE dbo.usp_CompleteReservation
    @reservation_id INT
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
            THROW 50060, N'לא ניתן להשלים את ההזמנה כרגע', 1;

        DECLARE @status VARCHAR(20);
        DECLARE @check_out DATE;
        DECLARE @total_price DECIMAL(19,2);
        DECLARE @total_paid DECIMAL(19,2);

        SELECT
            @status = status,
            @check_out = check_out,
            @total_price = total_price
        FROM dbo.Reservations WITH (UPDLOCK, HOLDLOCK)
        WHERE reservation_id = @reservation_id;

        IF @status IS NULL
            THROW 50061, N'ההזמנה אינה קיימת', 1;

        IF @status <> 'Confirmed'
            THROW 50062, N'ניתן להשלים רק הזמנה מאושרת', 1;

        IF @check_out > CAST(GETDATE() AS DATE)
            THROW 50063, N'טרם הגיע תאריך יציאת האורחים', 1;

        UPDATE dbo.Reservations
        SET status = 'Completed'
        WHERE reservation_id = @reservation_id;

        SELECT @total_paid = COALESCE(SUM(amount), 0)
        FROM dbo.Payments
        WHERE reservation_id = @reservation_id;

        COMMIT TRANSACTION;

        SELECT
            @reservation_id AS reservation_id,
            'Completed' AS status,
            @total_price AS total_price,
            @total_paid AS total_paid,
            @total_price - @total_paid AS remaining_balance;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO