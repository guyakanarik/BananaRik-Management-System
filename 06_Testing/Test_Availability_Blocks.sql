USE BananaRik;
GO

BEGIN TRY

    BEGIN TRANSACTION;

    -- בדיקת זמינות לפני החסימה
    EXEC dbo.usp_CheckAvailability
        @check_in = '2027-01-25',
        @check_out = '2027-01-27';

    -- יצירת חסימה לבקתה 3
    EXEC dbo.usp_AddAvailabilityBlock
        @cabin_id = 3,
        @start_date = '2027-01-25',
        @end_date = '2027-01-27',
        @reason = N'תחזוקה',
        @notes = N'חסימה לצורך בדיקה';

    -- בדיקת זמינות לאחר החסימה
    EXEC dbo.usp_CheckAvailability
        @check_in = '2027-01-25',
        @check_out = '2027-01-27';

    DECLARE @block_id INT;

    SELECT @block_id = block_id
    FROM dbo.AvailabilityBlocks
    WHERE cabin_id = 3
        AND start_date = '2027-01-25'
        AND end_date = '2027-01-27';

    -- שחרור החסימה
    EXEC dbo.usp_ReleaseAvailabilityBlock
        @block_id = @block_id;

    -- בדיקת זמינות לאחר השחרור
    EXEC dbo.usp_CheckAvailability
        @check_in = '2027-01-25',
        @check_out = '2027-01-27';

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;