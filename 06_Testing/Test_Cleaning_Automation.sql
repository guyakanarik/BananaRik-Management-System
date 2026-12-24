USE BananaRik;
GO

INSERT INTO dbo.CleaningTasks
(
    reservation_id,
    cabin_id,
    scheduled_date,
    status,
    notes
)
SELECT
    r.reservation_id,
    rc.cabin_id,
    r.check_out,
    'Pending',
    N'ניקיון לאחר יציאת אורחים'

FROM dbo.Reservations AS r

INNER JOIN dbo.ReservationCabins AS rc
    ON r.reservation_id = rc.reservation_id

WHERE r.status = 'Confirmed'

    AND r.check_out >= CAST(GETDATE() AS DATE)

    AND NOT EXISTS
    (
        SELECT 1
        FROM dbo.CleaningTasks AS ct
        WHERE ct.reservation_id = r.reservation_id
            AND ct.cabin_id = rc.cabin_id
    )

    AND NOT EXISTS
    (
        SELECT 1
        FROM dbo.CleaningTasks AS ct
        WHERE ct.reservation_id IS NULL
            AND ct.cabin_id = rc.cabin_id
            AND ct.scheduled_date = r.check_out
            AND ct.status <> 'Cancelled'
    );

SELECT *
FROM dbo.CleaningTasks
ORDER BY scheduled_date, cabin_id;