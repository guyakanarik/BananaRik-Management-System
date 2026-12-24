USE BananaRik;
GO

BEGIN TRY

    BEGIN TRANSACTION;

    -- חישוב מחיר ללא שמירת השינוי
    EXEC dbo.usp_RescheduleReservation
        @reservation_id = 6,
        @check_in = '2027-01-25',
        @check_out = '2027-01-27',
        @save = 0;

    -- בדיקה שהתאריכים המקוריים עדיין נשמרו
    SELECT *
    FROM dbo.Reservations
    WHERE reservation_id = 6;

    -- אישור ושמירת השינוי
    EXEC dbo.usp_RescheduleReservation
        @reservation_id = 6,
        @check_in = '2027-01-25',
        @check_out = '2027-01-27',
        @save = 1,
        @expected_price = 1300,
        @expected_old_check_in = '2027-01-10',
        @expected_old_check_out = '2027-01-12';

    -- בדיקת יתרה מעודכנת
    SELECT *
    FROM dbo.vw_ReservationBalances
    WHERE reservation_id = 6;

    -- בדיקת עדכון משימת הניקיון
    SELECT *
    FROM dbo.CleaningTasks
    WHERE reservation_id = 6;

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;