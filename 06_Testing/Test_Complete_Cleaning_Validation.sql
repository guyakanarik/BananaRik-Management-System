USE BananaRik;
GO

-- Test 1: Complete cleaning before check-out
BEGIN TRY
    BEGIN TRANSACTION;

    EXEC dbo.usp_CompleteCleaningTask
        @cleaning_id = 7;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message;
END CATCH;
GO

-- Test 2: Complete cleaning on check-out day
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Reservations
    SET
        check_in = DATEADD(DAY, -2, CAST(GETDATE() AS DATE)),
        check_out = CAST(GETDATE() AS DATE)
    WHERE reservation_id = 6;

    UPDATE dbo.CleaningTasks
    SET scheduled_date = CAST(GETDATE() AS DATE)
    WHERE cleaning_id = 7;

    EXEC dbo.usp_CompleteCleaningTask
        @cleaning_id = 7;

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message;
END CATCH;
GO

-- Verify original data
SELECT *
FROM dbo.CleaningTasks
WHERE cleaning_id = 7;

SELECT *
FROM dbo.Reservations
WHERE reservation_id = 6;