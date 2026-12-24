USE BananaRik;
GO

CREATE OR ALTER TRIGGER dbo.trg_ReservationCleaningTasks
ON dbo.Reservations
AFTER UPDATE
AS
BEGIN

    SET NOCOUNT ON;

    IF NOT UPDATE(status)
        RETURN;

    -- Create cleaning tasks when a reservation is confirmed

    INSERT INTO dbo.CleaningTasks
    (
        reservation_id,
        cabin_id,
        scheduled_date,
        status,
        notes
    )
    SELECT
        i.reservation_id,
        rc.cabin_id,
        i.check_out,
        'Pending',
        N'ניקיון לאחר יציאת אורחים'
    FROM inserted AS i

    INNER JOIN deleted AS d
        ON i.reservation_id = d.reservation_id

    INNER JOIN dbo.ReservationCabins AS rc
        ON i.reservation_id = rc.reservation_id

    WHERE i.status = 'Confirmed'
        AND d.status = 'Pending'

        AND NOT EXISTS
        (
            SELECT 1
            FROM dbo.CleaningTasks AS ct
            WHERE ct.reservation_id = i.reservation_id
                AND ct.cabin_id = rc.cabin_id
        );

    -- Cancel future cleaning tasks when a reservation is cancelled

    UPDATE ct

    SET ct.status = 'Cancelled'

    FROM dbo.CleaningTasks AS ct

    INNER JOIN inserted AS i
        ON ct.reservation_id = i.reservation_id

    INNER JOIN deleted AS d
        ON i.reservation_id = d.reservation_id

    WHERE i.status = 'Cancelled'
        AND d.status <> 'Cancelled'
        AND ct.status IN ('Pending', 'In Progress')
        AND ct.scheduled_date >= CAST(GETDATE() AS DATE);

END;
GO

PRINT N'אוטומציית משימות הניקיון נוצרה בהצלחה';