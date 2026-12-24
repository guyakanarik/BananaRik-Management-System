USE BananaRik;
GO

-- ניסיון לשנות הזמנה לתאריכים חסומים
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_RescheduleReservation
        @reservation_id = 14,
        @check_in = '2027-01-16',
        @check_out = '2027-01-17',
        @save = 0;

    ROLLBACK TRANSACTION;

    SELECT N'בדיקה נכשלה' AS test_result;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS error_number,
           ERROR_MESSAGE() AS error_message;

END CATCH;
GO

-- ניסיון לשנות הזמנה לתאריכים תפוסים
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_CreateReservation
        @customer_id = 1,
        @check_in = '2027-01-25',
        @check_out = '2027-01-27',
        @cabin_id1 = 1;

    EXEC dbo.usp_RescheduleReservation
        @reservation_id = 6,
        @check_in = '2027-01-25',
        @check_out = '2027-01-27',
        @save = 0;

    ROLLBACK TRANSACTION;

    SELECT N'בדיקה נכשלה' AS test_result;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS error_number,
           ERROR_MESSAGE() AS error_message;

END CATCH;
GO