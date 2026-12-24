USE BananaRik;
GO

BEGIN TRY

    BEGIN TRANSACTION;

    -- פרטי הלקוח לפני העדכון
    SELECT *
    FROM dbo.Customers
    WHERE customer_id = 1;

    -- עדכון פרטי לקוח לדוגמה
    EXEC dbo.usp_UpdateCustomer
        @customer_id = 1,
        @customer_name = N'לקוח לדוגמה א - מעודכן',
        @phone = '0500000099',
        @address = N'כתובת לבדיקה';

    -- פרטי הלקוח לאחר העדכון
    SELECT *
    FROM dbo.Customers
    WHERE customer_id = 1;

    -- בדיקת שמירת הקשר להזמנות
    SELECT
        reservation_id,
        customer_id,
        total_price,
        status
    FROM dbo.Reservations
    WHERE customer_id = 1;

    ROLLBACK TRANSACTION;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;

END CATCH;