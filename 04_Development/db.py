import pyodbc


def get_connection():
    connection_string = (
        "DRIVER={ODBC Driver 17 for SQL Server};"
        r"SERVER=.\SQLEXPRESS01;"
        "DATABASE=BananaRik;"
        "Trusted_Connection=yes;"
        "Encrypt=yes;"
        "TrustServerCertificate=yes;"
    )

    return pyodbc.connect(connection_string, timeout=5)


if __name__ == "__main__":
    connection = get_connection()

    try:
        cursor = connection.cursor()
        cursor.execute("SELECT COUNT(*) FROM Customers")

        total_customers = cursor.fetchone()[0]

        print("Connection successful!")
        print("Total customers:", total_customers)

    finally:
        connection.close()