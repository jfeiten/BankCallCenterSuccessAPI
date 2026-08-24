import sqlite3
from pathlib import Path

ROOT_DIR = Path(__file__).parent.parent
DB_NAME = "db.sqlite3"
DB_FILE = ROOT_DIR / DB_NAME

TABLE_NAME = 'customers'

connection = sqlite3.connect(DB_FILE)
cursor = connection.cursor()

cursor.execute(f'''
               CREATE TABLE IF NOT EXISTS {TABLE_NAME}
                (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                 name TEXT NOT NULL,
                 status TEXT NOT NULL,
                 telephone TEXT NOT NULL,
                 age INTEGER NOT NULL,
                 job TEXT NOT NULL,
                 marital_status TEXT NOT NULL,
                 education TEXT NOT NULL,
                 has_default_credit BOOLEAN NOT NULL,
                 has_housing_loan BOOLEAN NOT NULL,
                 has_personal_loan BOOLEAN NOT NULL,
                 contact_type TEXT NOT NULL,
                 last_contact_date TEXT NOT NULL,
                 last_contact_month TEXT NOT NULL,
                 last_contact_day_of_week TEXT NOT NULL,
                 campaign INTEGER NOT NULL,
                 last_contact_days INTEGER NULL,
                 previous_number_of_contacts INTEGER NOT NULL,
                 previous_outcome TEXT NOT NULL,
                 emp_var_rate REAL NOT NULL,
                 cons_price_idx REAL NOT NULL,
                 cons_conf_idx REAL NOT NULL,
                 euribor3m REAL NOT NULL,
                 nr_employed REAL NOT NULL,
                 truth_label TEXT DEFAULT NULL,
                 truth_label_at TIMESTAMP DEFAULT NULL,
                 predicted_score REAL DEFAULT NULL,
                 predicted_label TEXT DEFAULT NULL,
                 predicted_at TIMESTAMP DEFAULT NULL,
                 has_shap BOOLEAN NOT NULL DEFAULT FALSE,
                 customer_partition TEXT NOT NULL,
                 excluded BOOLEAN NOT NULL,
                 excluded_at TIMESTAMP,
                 updated_at TIMESTAMP,
                 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)
                ''')

# Create table for SHAP values
cursor.execute('''
    CREATE TABLE IF NOT EXISTS shap_values (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        feature_name TEXT NOT NULL,
        shap_value REAL NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
    )
''')

cursor.close()
connection.close()
