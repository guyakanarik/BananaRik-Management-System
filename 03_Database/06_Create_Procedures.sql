USE BananaRik;
GO

CREATE OR ALTER PROCEDURE usp_CheckAvailability
    @check_in DATE,
    @check_out DATE
AS
BEGIN
    SET NOCOUNT ON;

    IF @check_in IS NULL OR @check_out IS NULL
        OR @check_out <= @check_in
    BEGIN
        THROW 50001, N'טווח תאריכים לא תקין', 1;
    END;

    SELECT
        c.cabin_id,
        c.cabin_name
    FROM Cabins AS c
    WHERE c.is_active = 1
        AND NOT EXISTS (
            SELECT 1
            FROM ReservationCabins AS rc
            INNER JOIN Reservations AS r
                ON rc.reservation_id = r.reservation_id
            WHERE rc.cabin_id = c.cabin_id
                AND r.status IN ('Confirmed', 'Pending', 'Completed')
                AND r.check_in < @check_out
                AND r.check_out > @check_in
        )
        AND NOT EXISTS (
            SELECT 1
            FROM AvailabilityBlocks AS ab
            WHERE ab.cabin_id = c.cabin_id
                AND ab.start_date < @check_out
                AND ab.end_date > @check_in
        )
    ORDER BY c.cabin_id;
END;
GO

EXEC usp_CheckAvailability
    @check_in = '2027-01-10',
    @check_out = '2027-01-12';

	GO

CREATE OR ALTER PROCEDURE usp_CalculateBookingPrice
    @arrival DATE,
    @departure DATE,
    @cabin_count INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @arrival IS NULL OR @departure IS NULL
        OR @departure <= @arrival
    BEGIN
        THROW 50002, N'טווח תאריכים לא תקין', 1;
    END;

    IF @cabin_count IS NULL OR @cabin_count NOT BETWEEN 1 AND 3
    BEGIN
        THROW 50003, N'מספר בקתות לא תקין', 1;
    END;

    ;WITH StayDates AS (
        SELECT @arrival AS stay_date

        UNION ALL

        SELECT DATEADD(DAY, 1, stay_date)
        FROM StayDates
        WHERE DATEADD(DAY, 1, stay_date) < @departure
    )

    SELECT
        COUNT(*) AS total_nights,
        @cabin_count AS cabin_count,
        COUNT(*) - COUNT(p.nightly_price) AS missing_rates,
        CASE
            WHEN COUNT(*) = COUNT(p.nightly_price)
            THEN SUM(p.nightly_price * @cabin_count)
        END AS total_booking_price
    FROM StayDates AS d
    OUTER APPLY (
        SELECT TOP 1 nightly_price
        FROM Pricing
        WHERE d.stay_date BETWEEN start_date AND end_date
            AND (
                day_type = 'All'
                OR (
                    day_type = 'Weekend'
                    AND DATEDIFF(DAY, '19000101', d.stay_date) % 7 IN (4, 5)
                )
                OR (
                    day_type = 'Weekday'
                    AND DATEDIFF(DAY, '19000101', d.stay_date) % 7 NOT IN (4, 5)
                )
            )
        ORDER BY priority DESC, pricing_id
    ) AS p
    OPTION (MAXRECURSION 0);
END;
GO

EXEC usp_CalculateBookingPrice
    @arrival = '2027-01-14',
    @departure = '2027-01-17',
    @cabin_count = 2;

	GO

CREATE OR ALTER PROCEDURE usp_AddCustomer
    @customer_name NVARCHAR(100),
    @phone VARCHAR(20),
    @address NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    IF @customer_name IS NULL OR TRIM(@customer_name) = ''
        OR @phone IS NULL OR TRIM(@phone) = ''
    BEGIN
        THROW 50004, N'חובה להזין שם ומספר טלפון', 1;
    END;

    INSERT INTO Customers
        (customer_name, phone, address)
    VALUES
        (@customer_name, @phone, @address);

    SELECT SCOPE_IDENTITY() AS new_customer_id;
END;
GO

BEGIN TRANSACTION;

EXEC usp_AddCustomer
    @customer_name = N'לקוח לבדיקה',
    @phone = '0500000099',
    @address = N'נתניה';

SELECT *
FROM Customers
ORDER BY customer_id;

ROLLBACK TRANSACTION;

SELECT *
FROM Customers
ORDER BY customer_id;

GO

CREATE OR ALTER PROCEDURE usp_CreateReservation
    @customer_id INT,
    @check_in DATE,
    @check_out DATE,
    @cabin_id1 INT,
    @cabin_id2 INT = NULL,
    @cabin_id3 INT = NULL,
    @source_id INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @cabin_id1 IS NULL
        OR @cabin_id1 = @cabin_id2
        OR @cabin_id1 = @cabin_id3
        OR @cabin_id2 = @cabin_id3
    BEGIN
        THROW 50005, N'בחירת בקתות לא תקינה', 1;
    END;

    DECLARE @requested TABLE (cabin_id INT PRIMARY KEY);

    INSERT INTO @requested (cabin_id)
    SELECT cabin_id
    FROM (VALUES
        (@cabin_id1),
        (@cabin_id2),
        (@cabin_id3)
    ) AS cabins(cabin_id)
    WHERE cabin_id IS NOT NULL;

    DECLARE @cabin_count INT;
    SELECT @cabin_count = COUNT(*) FROM @requested;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50006, N'לא ניתן לשריין בקתות כרגע', 1;

        DECLARE @available TABLE (
            cabin_id INT,
            cabin_name NVARCHAR(50)
        );

        INSERT INTO @available
        EXEC usp_CheckAvailability
            @check_in = @check_in,
            @check_out = @check_out;

        IF EXISTS (
            SELECT 1
            FROM @requested AS r
            WHERE NOT EXISTS (
                SELECT 1
                FROM @available AS a
                WHERE a.cabin_id = r.cabin_id
            )
        )
        BEGIN
            THROW 50007, N'אחת הבקתות אינה זמינה', 1;
        END;

        DECLARE @quote TABLE (
            total_nights INT,
            cabin_count INT,
            missing_rates INT,
            total_booking_price DECIMAL(38,2)
        );

        INSERT INTO @quote
        EXEC usp_CalculateBookingPrice
            @arrival = @check_in,
            @departure = @check_out,
            @cabin_count = @cabin_count;

        DECLARE @total_price DECIMAL(10,2);

        SELECT @total_price = total_booking_price
        FROM @quote;

        IF @total_price IS NULL
            THROW 50008, N'לא נמצא מחיר מתאים', 1;

        INSERT INTO Reservations
        (
            customer_id,
            source_id,
            booking_date,
            check_in,
            check_out,
            total_price,
            status
        )
        VALUES
        (
            @customer_id,
            @source_id,
            CAST(GETDATE() AS DATE),
            @check_in,
            @check_out,
            @total_price,
            'Pending'
        );

        DECLARE @reservation_id INT = SCOPE_IDENTITY();

        INSERT INTO ReservationCabins
            (reservation_id, cabin_id)
        SELECT @reservation_id, cabin_id
        FROM @requested;

        COMMIT TRANSACTION;

        SELECT
            @reservation_id AS new_reservation_id,
            @total_price AS total_price,
            'Pending' AS status;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_CreateReservation
        @customer_id = 1,
        @check_in = '2027-01-14',
        @check_out = '2027-01-17',
        @cabin_id1 = 1,
        @cabin_id2 = 3,
        @source_id = 1;

    SELECT *
    FROM Reservations
    ORDER BY reservation_id;

    SELECT *
    FROM ReservationCabins
    ORDER BY reservation_id, cabin_id;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_CreateReservation
        @customer_id = 2,
        @check_in = '2027-01-10',
        @check_out = '2027-01-12',
        @cabin_id1 = 1,
        @source_id = 2;

    ROLLBACK TRANSACTION;

    SELECT N'הבדיקה נכשלה' AS test_result;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    SELECT
        ERROR_NUMBER() AS error_number,
        ERROR_MESSAGE() AS error_message;
END CATCH;

SELECT COUNT(*) AS total_reservations
FROM Reservations;

GO

CREATE OR ALTER PROCEDURE usp_AddPayment
    @reservation_id INT,
    @payment_date DATE,
    @amount DECIMAL(10,2),
    @payment_type VARCHAR(20),
    @payment_method NVARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @amount IS NULL OR @amount <= 0
        THROW 50009, N'סכום תשלום לא תקין', 1;

    IF @payment_type IS NULL
        OR @payment_type NOT IN ('Deposit', 'Final')
        THROW 50010, N'סוג תשלום לא תקין', 1;

    IF @payment_date IS NULL
        THROW 50011, N'חובה להזין תאריך תשלום', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @total_price DECIMAL(10,2);
        DECLARE @total_paid DECIMAL(38,2);
        DECLARE @status VARCHAR(20);

        SELECT
            @total_price = total_price,
            @status = status
        FROM Reservations WITH (UPDLOCK, HOLDLOCK)
        WHERE reservation_id = @reservation_id;

        IF @total_price IS NULL
            THROW 50012, N'ההזמנה אינה קיימת', 1;

        IF @status = 'Cancelled'
            THROW 50013, N'ההזמנה מבוטלת', 1;

        SELECT @total_paid = COALESCE(SUM(amount), 0)
        FROM Payments
        WHERE reservation_id = @reservation_id;

        IF @amount > @total_price - @total_paid
            THROW 50014, N'סכום התשלום גבוה מהיתרה', 1;

        INSERT INTO Payments
        (
            reservation_id,
            payment_date,
            amount,
            payment_type,
            payment_method
        )
        VALUES
        (
            @reservation_id,
            @payment_date,
            @amount,
            @payment_type,
            @payment_method
        );

        DECLARE @payment_id INT = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT
            @payment_id AS new_payment_id,
            @total_paid + @amount AS total_paid,
            @total_price - @total_paid - @amount 
                AS remaining_balance;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_AddPayment
        @reservation_id = 3,
        @payment_date = '2026-12-21',
        @amount = 500,
        @payment_type = 'Deposit',
        @payment_method = N'ביט';

    SELECT *
    FROM vw_ReservationBalances
    WHERE reservation_id = 3;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

GO

CREATE OR ALTER PROCEDURE usp_ConfirmReservation
    @reservation_id INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE Reservations
    SET status = 'Confirmed'
    WHERE reservation_id = @reservation_id
        AND status = 'Pending'
        AND EXISTS (
            SELECT 1
            FROM Payments
            WHERE reservation_id = @reservation_id
                AND payment_type = 'Deposit'
                AND amount > 0
        );

    IF @@ROWCOUNT = 0
    BEGIN
        THROW 50015, N'לא ניתן לאשר את ההזמנה', 1;
    END;

    SELECT
        reservation_id,
        status
    FROM Reservations
    WHERE reservation_id = @reservation_id;
END;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_AddPayment
        @reservation_id = 4,
        @payment_date = '2026-12-21',
        @amount = 500,
        @payment_type = 'Deposit',
        @payment_method = N'ביט';

    EXEC usp_ConfirmReservation
        @reservation_id = 4;

    SELECT *
    FROM vw_ReservationBalances
    WHERE reservation_id = 4;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

GO

CREATE OR ALTER PROCEDURE usp_CancelReservation
    @reservation_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @lock_result INT;

        EXEC @lock_result = sys.sp_getapplock
            @Resource = 'BananaRik.BookingCalendar',
            @LockMode = 'Exclusive',
            @LockOwner = 'Transaction',
            @LockTimeout = 10000;

        IF @lock_result < 0
            THROW 50016, N'לא ניתן לבצע ביטול כרגע', 1;

        UPDATE Reservations
        SET status = 'Cancelled'
        WHERE reservation_id = @reservation_id
            AND status IN ('Pending', 'Confirmed');

        IF @@ROWCOUNT = 0
            THROW 50017, N'לא ניתן לבטל את ההזמנה', 1;

        SELECT
            r.reservation_id,
            r.status,
            COALESCE(SUM(p.amount), 0) AS payments_received
        FROM Reservations AS r
        LEFT JOIN Payments AS p
            ON r.reservation_id = p.reservation_id
        WHERE r.reservation_id = @reservation_id
        GROUP BY r.reservation_id, r.status;

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_CheckAvailability
        @check_in = '2026-12-28',
        @check_out = '2026-12-30';

    EXEC usp_CancelReservation
        @reservation_id = 4;

    EXEC usp_CheckAvailability
        @check_in = '2026-12-28',
        @check_out = '2026-12-30';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

GO

CREATE OR ALTER PROCEDURE usp_CompleteCleaningTask
    @cleaning_id INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE CleaningTasks
    SET
        status = 'Completed',
        completed_at = GETDATE()
    WHERE cleaning_id = @cleaning_id
        AND status = 'Pending';

    IF @@ROWCOUNT = 0
        THROW 50018, N'לא ניתן לעדכן את משימת הניקיון', 1;

    SELECT
        cleaning_id,
        cabin_id,
        status,
        completed_at
    FROM CleaningTasks
    WHERE cleaning_id = @cleaning_id;
END;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC usp_CompleteCleaningTask
        @cleaning_id = 3;

    SELECT *
    FROM vw_PendingCleaningTasks
    ORDER BY scheduled_date, cabin_name;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;