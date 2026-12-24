USE BananaRik;
GO

SET XACT_ABORT ON;

BEGIN TRY

    BEGIN TRANSACTION;

    ALTER TABLE dbo.CleaningTasks
    ADD reservation_id INT NULL;

    EXEC(N'
        ALTER TABLE dbo.CleaningTasks
        ADD CONSTRAINT FK_CleaningTasks_ReservationCabins
        FOREIGN KEY (reservation_id, cabin_id)
        REFERENCES dbo.ReservationCabins
        (reservation_id, cabin_id);
    ');

    EXEC(N'
        CREATE UNIQUE INDEX UX_CleaningTasks_ReservationCabin
        ON dbo.CleaningTasks (reservation_id, cabin_id)
        WHERE reservation_id IS NOT NULL;
    ');

    DECLARE @constraint_name SYSNAME;

    SELECT @constraint_name = name
    FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('dbo.CleaningTasks')
      AND parent_column_id = COLUMNPROPERTY(
          OBJECT_ID('dbo.CleaningTasks'),
          'status',
          'ColumnId'
      );

    IF @constraint_name IS NULL
        THROW 50030, N'לא נמצא אילוץ הסטטוס הקיים', 1;

    DECLARE @sql NVARCHAR(MAX);

    SET @sql = N'ALTER TABLE dbo.CleaningTasks DROP CONSTRAINT '
        + QUOTENAME(@constraint_name);

    EXEC sp_executesql @sql;

    ALTER TABLE dbo.CleaningTasks
    ADD CONSTRAINT CK_CleaningTasks_Status
    CHECK (
        status IN (
            'Pending',
            'In Progress',
            'Completed',
            'Cancelled'
        )
    );

    COMMIT TRANSACTION;

    PRINT N'טבלת משימות הניקיון שודרגה בהצלחה';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;