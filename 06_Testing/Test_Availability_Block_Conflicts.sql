USE BananaRik;
GO

-- ניסיון לחסום בקתה שכבר מוזמנת
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_AddAvailabilityBlock
        @cabin_id = 1,
        @start_date = '2027-01-10',
        @end_date = '2027-01-12',
        @reason = N'תחזוקה';

    ROLLBACK TRANSACTION;

    SELECT N'בדיקה נכשלה - החסימה אושרה' AS test_result;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS error_number,
           ERROR_MESSAGE() AS error_message;

END CATCH;
GO

-- ניסיון ליצור חסימה חופפת
BEGIN TRY

    BEGIN TRANSACTION;

    EXEC dbo.usp_AddAvailabilityBlock
        @cabin_id = 2,
        @start_date = '2027-01-16',
        @end_date = '2027-01-17',
        @reason = N'תחזוקה';

    ROLLBACK TRANSACTION;

    SELECT N'בדיקה נכשלה - החסימה אושרה' AS test_result;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT ERROR_NUMBER() AS error_number,
           ERROR_MESSAGE() AS error_message;

END CATCH;
GO