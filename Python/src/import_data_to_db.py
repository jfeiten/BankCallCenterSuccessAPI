import sqlite3
import pandas as pd
from pathlib import Path
from typing import List, Dict
from datetime import datetime
import random  # Add this import at the top

# Database configuration
ROOT_DIR = Path(__file__).parent.parent
DB_NAME = "db.sqlite3"
DB_FILE = ROOT_DIR / DB_NAME
TABLE_NAME = 'customers'

# CSV file path
CSV_FILE = ROOT_DIR / 'data' / 'sample_data.csv'

def get_database_connection() -> sqlite3.Connection:
    """Create and return a database connection."""
    return sqlite3.connect(DB_FILE)

def get_db_columns(conn: sqlite3.Connection) -> List[str]:
    """Get the list of columns from the database table."""
    cursor = conn.cursor()
    cursor.execute(f"PRAGMA table_info({TABLE_NAME})")
    columns = [column[1] for column in cursor.fetchall()]
    cursor.close()
    return columns

def read_csv_file() -> pd.DataFrame:
    """Read and return the CSV file as a pandas DataFrame."""
    df = pd.read_csv(CSV_FILE)
    
    # get random 10 rows
    df = df.sample(n=10)

    # Convert object columns to string type
    for column in df.select_dtypes(include=['object']).columns:
        df[column] = df[column].astype('string')
    
    return df

def get_column_mapping() -> Dict[str, str]:
    """Return the mapping between CSV columns and database columns."""
    return {
        'age': 'age',
        'job': 'job',
        'marital': 'marital_status',
        'education': 'education',
        'default': 'has_default_credit',
        'housing': 'has_housing_loan',
        'loan': 'has_personal_loan',
        'contact': 'contact_type',
        'month': 'last_contact_month',
        'day_of_week': 'last_contact_day_of_week',
        'campaign': 'campaign',
        'previous': 'previous_number_of_contacts',
        'poutcome': 'previous_outcome',
        'emp.var.rate': 'emp_var_rate',
        'cons.price.idx': 'cons_price_idx',
        'cons.conf.idx': 'cons_conf_idx',
        'euribor3m': 'euribor3m',
        'nr.employed': 'nr_employed',
        'outcome': 'truth_label',
        'days_since_last_contact': 'last_contact_days',
        'customer_partition': 'customer_partition'
    }

def add_required_fields(df: pd.DataFrame) -> pd.DataFrame:
    """Add required fields that are not in the CSV."""
    # Add timestamp fields
    current_time = datetime.now()
    df['excluded'] = False
    df['excluded_at'] = None
    df['updated_at'] = current_time
    df['created_at'] = current_time
    df['predicted_at'] = current_time
    df['predicted_score'] = None
    df['predicted_label'] = None
    
    # Add truth label timestamp
    df['truth_label_at'] = current_time  # Set to current time since we have truth labels
    
    # Add generated fields
    df['name'] = [f"Customer_{i+1}" for i in range(len(df))]
    df['telephone'] = [f"+351{900000000 + i}" for i in range(len(df))]
    
    # Randomly assign customer status
    possible_statuses = [
        "Pending",
        "In Progress",
        "Subscribed",
        "Not Subscribed",
        "Contact Failed"
    ]
    df['status'] = [random.choice(possible_statuses) for _ in range(len(df))]
    
    return df

def validate_dataframe(df: pd.DataFrame) -> None:
    """Validate the DataFrame has all required fields and no NULL values."""
    required_fields = [
        'name', 'telephone', 'age', 'job', 'marital_status', 'education',
        'has_default_credit', 'has_housing_loan', 'has_personal_loan',
        'contact_type', 'last_contact_date', 'last_contact_month',
        'last_contact_day_of_week', 'campaign', 'last_contact_days',
        'previous_number_of_contacts', 'previous_outcome', 'emp_var_rate',
        'cons_price_idx', 'cons_conf_idx', 'euribor3m', 'nr_employed',
        'truth_label', 'truth_label_at', 'predicted_score', 'predicted_label',
        'predicted_at', 'customer_partition', 'excluded', 'excluded_at',
        'updated_at', 'created_at'
    ]
    
    # Check for missing fields
    missing_fields = [field for field in required_fields if field not in df.columns]
    if missing_fields:
        raise ValueError(f"Missing required fields: {missing_fields}")
    
    # Check for NULL values
    # We only check for NULLs in fields that are NOT allowed to be NULL in the database schema
    non_nullable_fields_in_db = [
        'name', 'telephone', 'age', 'job', 'marital_status', 'education',
        'has_default_credit', 'has_housing_loan', 'has_personal_loan',
        'contact_type', 'last_contact_date', 'last_contact_month',
        'last_contact_day_of_week', 'campaign',
        'previous_number_of_contacts', 'previous_outcome', 'emp_var_rate',
        'cons_price_idx', 'cons_conf_idx', 'euribor3m', 'nr_employed',
        'customer_partition', 'excluded'
    ]
    
    # Filter dataframe to only include non-nullable fields present in df
    df_for_null_check = df[[field for field in non_nullable_fields_in_db if field in df.columns]]
    
    null_fields = df_for_null_check.columns[df_for_null_check.isnull().any()].tolist()
    if null_fields:
        raise ValueError(f"NULL values found in non-nullable fields: {null_fields}")
    
    return df

def rename_columns(df: pd.DataFrame, column_mapping: Dict[str, str]) -> pd.DataFrame:
    """Rename DataFrame columns according to the mapping."""
    return df.rename(columns=column_mapping)

def import_data_to_db(conn: sqlite3.Connection, df: pd.DataFrame) -> None:
    """Import the DataFrame data into the database."""
    df.to_sql(TABLE_NAME, conn, if_exists='append', index=False)

def convert_dates(df: pd.DataFrame) -> pd.DataFrame:
    """Convert last_contact_days to last_contact_date."""
    reference_date = datetime.now()
    
    def convert_to_date(x):
        if pd.isna(x) or x == 'not_contacted':
            return reference_date.strftime('%Y-%m-%d')
        try:
            return (reference_date - pd.Timedelta(days=int(float(x)))).strftime('%Y-%m-%d')
        except (ValueError, TypeError):
            return reference_date.strftime('%Y-%m-%d')
    
    df['last_contact_date'] = df['last_contact_days'].apply(convert_to_date)
    return df

def clean_last_contact_days(df: pd.DataFrame) -> pd.DataFrame:
    """Clean last_contact_days field by converting intervals and invalid values to integers or NULL."""
    def clean_value(x):
        if pd.isna(x) or x == 'not_contacted' or x == 'NA' or x == '':
            return None
        
        # Handle interval strings
        if isinstance(x, str):
            if x == "0-5":
                return 0
            elif x == "6-10":
                return 6
            elif x == "10-19":
                return 10
            elif x == "20-more":
                return 20
        
        # Handle numeric values
        try:
            return int(float(x))
        except (ValueError, TypeError):
            return None
    
    df['last_contact_days'] = df['last_contact_days'].apply(clean_value)
    return df

def main():
    """Main function to orchestrate the data import process."""
    try:
        # Get database connection
        conn = get_database_connection()
        
        # Get database columns
        db_columns = get_db_columns(conn)
        print(f"Database columns: {db_columns}")
        
        # Read CSV data
        df = read_csv_file()
        print("\nOriginal DataFrame columns:")
        print(df.dtypes)
        
        # Get and apply column mapping
        column_mapping = get_column_mapping()
        df = rename_columns(df, column_mapping)
        
        # Clean last_contact_days field
        df = clean_last_contact_days(df)
        
        # Prepare DataFrame for import
        df = add_required_fields(df)
        df = convert_dates(df)
        df = validate_dataframe(df)
        print("\nPrepared DataFrame columns:")
        print(df.dtypes)
        
        # Import data
        import_data_to_db(conn, df)
        print(f"\nData imported successfully to {TABLE_NAME}")
        
    except Exception as e:
        print(f"Error during import: {str(e)}")
    finally:
        if 'conn' in locals():
            conn.close()

if __name__ == "__main__":
    main()




