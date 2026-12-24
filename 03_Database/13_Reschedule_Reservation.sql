USE BananaRik;
GO

CREATE OR ALTER PROCEDURE dbo.usp_RescheduleReservation
    @reservation_id INT,
    @check_in DATE,
    @check_out DATE,
    @save BIT = 0,
    @expected_price DECIMAL(10,2) = NULL,
    @expected_old_check_in DATE = NULL,
    @expected_old_check_out DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @today DATE = CAST(GETDATE() AS DATE);

    IF @check_in IS NULL
        OR @check_out IS NULL
        OR @check_in < @today
        OR @check_out <= @check_in
        THROW 50070, N'טווח תאריכים לא תקין', 1;

    BEGIN TRY

        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50071, N'לא ניתן לעדכן הזמנה כרגע', 1;

        DECLARE @status VARCHAR(20);
        DECLARE @old_check_in DATE;
        DECLARE @old_check_out DATE;
        DECLARE @old_price DECIMAL(10,2);
        DECLARE @new_price DECIMAL(10,2);
        DECLARE @total_paid DECIMAL(19,2);
        DECLARE @cabin_count INT;

        SELECT
            @status = status,
            @old_check_in = check_in,
            @old_check_out = check_out,
            @old_price = total_price
        FROM dbo.Reservations WITH (UPDLOCK, HOLDLOCK)
        WHERE reservation_id = @reservation_id;

        IF @status IS NULL
            THROW 50072, N'ההזמנה אינה קיימת', 1;

        IF @status NOT IN ('Pending', 'Confirmed')
            OR @old_check_in <= @today
            THROW 50073, N'לא ניתן לשנות הזמנה במצב הנוכחי', 1;

        IF @check_in = @old_check_in
            AND @check_out = @old_check_out
            THROW 50074, N'לא בוצע שינוי בתאריכים', 1;

        SELECT @cabin_count = COUNT(*)
        FROM dbo.ReservationCabins
        WHERE reservation_id = @reservation_id;

        IF @cabin_count NOT BETWEEN 1 AND 3
            THROW 50075, N'מספר בקתות לא תקין', 1;

        -- בדיקת התנגשויות עם הזמנות אחרות
        IF EXISTS
        (
            SELECT 1
            FROM dbo.ReservationCabins AS original
            INNER JOIN dbo.ReservationCabins AS other
                ON original.cabin_id = other.cabin_id
            INNER JOIN dbo.Reservations AS r
                ON other.reservation_id = r.reservation_id
            WHERE original.reservation_id = @reservation_id
                AND r.reservation_id <> @reservation_id
                AND r.status IN
                    ('Pending', 'Confirmed', 'Completed')
                AND r.check_in < @check_out
                AND r.check_out > @check_in
        )
            THROW 50076, N'אחת הבקתות מוזמנת בתאריכים החדשים', 1;

        -- בדיקת חסימות
        IF EXISTS
        (
            SELECT 1
            FROM dbo.ReservationCabins AS rc
            INNER JOIN dbo.AvailabilityBlocks AS b
                ON rc.cabin_id = b.cabin_id
            WHERE rc.reservation_id = @reservation_id
                AND b.start_date < @check_out
                AND b.end_date > @check_in
        )
            THROW 50077, N'אחת הבקתות חסומה בתאריכים החדשים', 1;

        -- בדיקת בקתות פעילות
        IF EXISTS
        (
            SELECT 1
            FROM dbo.ReservationCabins AS rc
            INNER JOIN dbo.Cabins AS c
                ON rc.cabin_id = c.cabin_id
            WHERE rc.reservation_id = @reservation_id
                AND c.is_active = 0
        )
            THROW 50078, N'אחת הבקתות אינה פעילה', 1;

        -- חישוב המחיר החדש
        DECLARE @quote TABLE
        (
            total_nights INT,
            cabin_count INT,
            missing_rates INT,
            total_booking_price DECIMAL(38,2)
        );

        INSERT INTO @quote
        EXEC dbo.usp_CalculateBookingPrice
            @arrival = @check_in,
            @departure = @check_out,
            @cabin_count = @cabin_count;

        SELECT @new_price =
            TRY_CONVERT(DECIMAL(10,2), total_booking_price)
        FROM @quote;

        IF @new_price IS NULL
            THROW 50079, N'לא נמצא מחיר תקין לתאריכים החדשים', 1;

        SELECT @total_paid = COALESCE(SUM(amount), 0)
        FROM dbo.Payments
        WHERE reservation_id = @reservation_id;

        IF @new_price < @total_paid
            THROW 50080, N'המחיר החדש נמוך מהסכום שכבר שולם', 1;

        -- בדיקת משימות ניקיון מקושרות
        IF EXISTS
        (
            SELECT 1
            FROM dbo.CleaningTasks WITH (UPDLOCK, HOLDLOCK)
            WHERE reservation_id = @reservation_id
                AND status <> 'Pending'
        )
            THROW 50081, N'קיימת משימת ניקיון שאינה ניתנת לעדכון', 1;

        -- שמירת השינוי רק לאחר אישור
        IF @save = 1
        BEGIN

            IF @expected_price IS NULL
                OR @expected_old_check_in IS NULL
                OR @expected_old_check_out IS NULL
                OR @expected_price <> @new_price
                OR @expected_old_check_in <> @old_check_in
                OR @expected_old_check_out <> @old_check_out
                THROW 50082, N'הנתונים השתנו, יש לחשב מחדש', 1;

            UPDATE dbo.Reservations
            SET check_in = @check_in,
                check_out = @check_out,
                total_price = @new_price
            WHERE reservation_id = @reservation_id;

            UPDATE dbo.CleaningTasks
            SET scheduled_date = @check_out
            WHERE reservation_id = @reservation_id
                AND status = 'Pending';

            -- השלמת משימות חסרות להזמנה מאושרת
            IF @status = 'Confirmed'
            BEGIN

                INSERT INTO dbo.CleaningTasks
                (
                    reservation_id,
                    cabin_id,
                    scheduled_date,
                    status,
                    notes
                )
                SELECT
                    rc.reservation_id,
                    rc.cabin_id,
                    @check_out,
                    'Pending',
                    N'ניקיון לאחר יציאת אורחים'
                FROM dbo.ReservationCabins AS rc
                WHERE rc.reservation_id = @reservation_id
                    AND NOT EXISTS
                    (
                        SELECT 1
                        FROM dbo.CleaningTasks AS ct
                        WHERE ct.reservation_id = rc.reservation_id
                            AND ct.cabin_id = rc.cabin_id
                    );

            END;

        END;

        COMMIT TRANSACTION;

        SELECT
            @reservation_id AS reservation_id,
            @old_check_in AS old_check_in,
            @old_check_out AS old_check_out,
            @check_in AS new_check_in,
            @check_out AS new_check_out,
            @old_price AS old_price,
            @new_price AS new_price,
            @total_paid AS total_paid,
            @new_price - @total_paid AS remaining_balance,
            @status AS status,
            @save AS changes_saved;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH;
END;
GO