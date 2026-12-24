USE BananaRik;
GO

-- ניסיון להשלים הזמנה עתידית
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_CompleteReservation
        @reservation_id = 6;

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

-- ניסיון להשלים הזמנה מבוטלת
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_CompleteReservation
        @reservation_id = 3;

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