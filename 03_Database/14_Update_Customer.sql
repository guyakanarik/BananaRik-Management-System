USE BananaRik;
GO

CREATE OR ALTER PROCEDURE dbo.usp_UpdateCustomer
    @customer_id INT,
    @customer_name NVARCHAR(100),
    @phone VARCHAR(20),
    @address NVARCHAR(200) = NULL
AS
BEGIN

    SET NOCOUNT ON;

    IF @customer_name IS NULL
        OR TRIM(@customer_name) = ''
        OR @phone IS NULL
        OR TRIM(@phone) = ''
    BEGIN

        THROW 50004, N'חובה להזין שם ומספר טלפון', 1;

    END;

    UPDATE dbo.Customers
    SET
        customer_name = TRIM(@customer_name),
        phone = TRIM(@phone),
        address = NULLIF(TRIM(@address), N'')
    WHERE customer_id = @customer_id;

    IF @@ROWCOUNT = 0
        THROW 50083, N'הלקוח אינו קיים', 1;

    SELECT @customer_id AS updated_customer_id;

END;
GO