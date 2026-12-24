USE BananaRik;
GO

BEGIN TRY

    BEGIN TRANSACTION;

    -- הכנת הזמנת דמה להשלמה עם יתרה פתוחה
    UPDATE dbo.Reservations
    SET status = 'Confirmed',
        total_price = 1900
    WHERE reservation_id = 1
        AND status = 'Completed';

    IF @@ROWCOUNT <> 1
        THROW 50990, N'נתוני הבדיקה אינם מתאימים', 1;

    -- השלמת ההזמנה
    EXEC dbo.usp_CompleteReservation
        @reservation_id = 1;

    -- בדיקה שהחוב עדיין מופיע ביתרות
    SELECT *
    FROM dbo.vw_ReservationBalances
    WHERE reservation_id = 1;

    -- הזנת תשלום לאחר השלמת ההזמנה
    DECLARE @today DATE = CAST(GETDATE() AS DATE);

    EXEC dbo.usp_AddPayment
        @reservation_id = 1,
        @payment_date = @today,
        @amount = 100,
        @payment_type = 'Final',
        @payment_method = N'Bit';

    -- בדיקת היתרה לאחר התשלום
    SELECT *
    FROM dbo.vw_ReservationBalances
    WHERE reservation_id = 1;

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;