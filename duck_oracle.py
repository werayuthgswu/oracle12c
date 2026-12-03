import pyodbc
import duckdb
import pandas as pd

# Oracle ODBC connection parameters
dsn = 'OracleDB'       # Matches [OracleDB] in your odbc.ini
user = 'duckdb_user'
password = 'duckpass'

try:
    # 1️⃣ Connect to Oracle via ODBC
    conn = pyodbc.connect(f'DSN={dsn};UID={user};PWD={password};AUTOCOMMIT=1')
    cursor = conn.cursor()

    cursor.execute("ALTER SESSION SET CURRENT_SCHEMA = SYS")
    
    # 2️⃣ Fetch table names from Oracle
    cursor.execute("SELECT table_name FROM user_tables")
    rows = cursor.fetchall()

    # 3️⃣ Convert to pandas DataFrame
    df = pd.DataFrame(rows, columns=[desc[0] for desc in cursor.description])
    print(df)

    # 4️⃣ Connect to DuckDB (in-memory)
    duckdb_conn = duckdb.connect(database=':memory:')

    # 5️⃣ Load Oracle data into DuckDB
    duckdb_conn.register('oracle_tables', df)

    # 6️⃣ Query in DuckDB
    result = duckdb_conn.execute("SELECT * FROM oracle_tables").fetchall()
    print(result)

except pyodbc.Error as e:
    print("ODBC Error:", e)
finally:
    cursor.close()
    conn.close()
