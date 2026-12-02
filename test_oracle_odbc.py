import pyodbc

# Connection parameters
dsn = 'OracleDB'       # Matches [OracleDB] in your .ini
user = 'duckdb_user'   # Matches UID
password = 'duckpass'  # Matches PWD

try:
    # Connect using ODBC DSN
    conn = pyodbc.connect(f'DSN={dsn};UID={user};PWD={password}')
    cursor = conn.cursor()
    
    # Test query
    cursor.execute("SELECT 'Connection Successful!' FROM dual")
    row = cursor.fetchone()
    
    if row:
        print(row[0])
    
    # Close connection
    cursor.close()
    conn.close()
    
except pyodbc.Error as e:
    print("Error connecting to Oracle:", e)
