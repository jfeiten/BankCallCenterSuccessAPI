from fastapi import FastAPI, HTTPException, Depends, status
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from fastapi.middleware.cors import CORSMiddleware
from typing import List, Optional, Dict
import sqlite3
from pathlib import Path
from pydantic import BaseModel
from datetime import datetime
import os
import subprocess
import json
import tempfile
import shlex
from dotenv import load_dotenv
import secrets

try:
    from .import_data_to_db import get_column_mapping  # Try relative import first
except ImportError:
    from import_data_to_db import get_column_mapping  # Fallback to absolute import

# Load environment variables
load_dotenv()

# Get credentials from environment variables
API_USERNAME = os.getenv("API_USERNAME", "admin")
API_PASSWORD = os.getenv("API_PASSWORD", "your_secure_password_here")

# Database configuration
ROOT_DIR = Path(__file__).parent.parent
DB_NAME = "db.sqlite3"
DB_FILE = ROOT_DIR / DB_NAME
TABLE_NAME = 'customers'

# Security
security = HTTPBasic()

def verify_credentials(credentials: HTTPBasicCredentials = Depends(security)):
    """Verify the credentials against environment variables."""
    correct_username = secrets.compare_digest(credentials.username, API_USERNAME)
    correct_password = secrets.compare_digest(credentials.password, API_PASSWORD)
    
    if not (correct_username and correct_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect username or password",
            headers={"WWW-Authenticate": "Basic"},
        )
    return credentials.username

app = FastAPI(title="Customer API", description="API for accessing customer information")

# Configure CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Allows all origins
    allow_credentials=True,
    allow_methods=["*"],  # Allows all methods
    allow_headers=["*"],  # Allows all headers
)

class CustomerResponse(BaseModel):
    id: int
    name: str
    telephone: str
    status: str
    predicted_score: Optional[float]
    predicted_label: Optional[str]

    class Config:
        from_attributes = True

class CustomerDetailResponse(BaseModel):
    name: str
    telephone: str
    age: int
    job: str
    marital_status: str
    education: str
    has_default_credit: str
    has_housing_loan: str
    has_personal_loan: str
    contact_type: str
    last_contact_date: str
    last_contact_month: str
    last_contact_day_of_week: str
    campaign: int
    last_contact_days: Optional[int]
    previous_number_of_contacts: int
    previous_outcome: str
    emp_var_rate: float
    cons_price_idx: float
    cons_conf_idx: float
    euribor3m: float
    nr_employed: float
    status: str
    predicted_score: Optional[float]
    predicted_label: Optional[str]
    truth_label: Optional[str]
    customer_partition: str
    excluded: bool
    excluded_at: Optional[str]
    updated_at: Optional[str]
    created_at: str
    predicted_at: Optional[str]
    truth_label_at: Optional[str]

    class Config:
        from_attributes = True

class PredictionResponse(BaseModel):
    customer_id: int
    predicted_score: Optional[float]
    predicted_label: Optional[str]
    prediction_explanation: Optional[str]

    class Config:
        from_attributes = True

class CreateCustomerRequest(BaseModel):
    name: str
    telephone: str
    age: int
    job: str
    marital_status: str
    education: str
    has_default_credit: str
    has_housing_loan: str
    has_personal_loan: str
    contact_type: str
    last_contact_date: str
    last_contact_month: str
    last_contact_day_of_week: str
    campaign: int
    last_contact_days: Optional[int]
    previous_number_of_contacts: int
    previous_outcome: str
    emp_var_rate: float
    cons_price_idx: float
    cons_conf_idx: float
    euribor3m: float
    nr_employed: float
    status: str # e.g., 'new', 'contacted'
    customer_partition: str # e.g., 'unseen'
    excluded: bool = False # Default to False

class ShapValueResponse(BaseModel):
    feature_name: str
    shap_value: float

    class Config:
        from_attributes = True

def get_database_connection():
    """Create and return a database connection."""
    return sqlite3.connect(DB_FILE)

@app.get("/list_customers/", response_model=List[CustomerResponse])
async def get_customers(username: str = Depends(verify_credentials)):
    """
    Get all customers with their basic information and predictions.
    Returns a list of customers with their ID, name, phone number, status, predicted score, and predicted label.
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()
        
        query = """
        SELECT 
            rowid,
            name,
            telephone,
            status,
            predicted_score,
            predicted_label
        FROM customers
        """
        
        cursor.execute(query)
        customers = cursor.fetchall()
        
        # Convert to list of dictionaries
        customer_list = []
        for customer in customers:
            customer_dict = {
                "id": customer[0],
                "name": customer[1],
                "telephone": customer[2],
                "status": customer[3],
                "predicted_score": customer[4],
                "predicted_label": customer[5]
            }
            customer_list.append(customer_dict)
        
        return customer_list
    
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

@app.get("/customers/{customer_id}", response_model=CustomerDetailResponse)
async def get_customer(customer_id: int, username: str = Depends(verify_credentials)):
    """
    Get all data for a specific customer by ID.
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()
        
        query = """
        SELECT *
        FROM customers
        WHERE id = ?
        """
        
        cursor.execute(query, (customer_id,))
        customer = cursor.fetchone()
        
        if not customer:
            raise HTTPException(status_code=404, detail=f"Customer with ID {customer_id} not found")
        
        # Get column names
        columns = [description[0] for description in cursor.description]
        
        # Convert to dictionary
        customer_dict = dict(zip(columns, customer))
        
        return customer_dict
    
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

def reverse_column_mapping() -> Dict[str, str]:
    """Return the reverse mapping between database columns and CSV columns."""
    mapping = get_column_mapping()
    # Ensure we only reverse map keys that exist as values in the original mapping
    # This filters out database columns that weren't created from a CSV column
    return {v: k for k, v in mapping.items() if v in mapping.values()}

@app.get("/predict_score/")
async def predict_score(customer_id: int, username: str = Depends(verify_credentials)):
    """
    Get prediction score for a specific customer by running the R prediction script.
    Returns the prediction score and predicted label.
    """
    try:
        # Get customer data
        customer_data = await get_customer(customer_id)
        
        # Get reverse column mapping
        column_mapping = reverse_column_mapping()
        
        # Transform data to only include column names and values
        transformed_data = {}
        for db_col, csv_col in column_mapping.items():
            if db_col in customer_data:
                transformed_data[csv_col] = customer_data[db_col]
        
        # Create a temporary file to store the JSON data
        with tempfile.NamedTemporaryFile(mode='w', suffix='.json', delete=False) as temp_file:
            json.dump(transformed_data, temp_file)
            temp_file_path = temp_file.name

        # Construct the path to the R script and project directory
        r_project_dir = os.path.join(ROOT_DIR.parent, 'R')
        r_script_path = os.path.join(r_project_dir, 'src', 'predict.R')
        
        # Run R script with renv::load() and pass the JSON file path as a command line argument
        run_r_script_cmd = f"Rscript -e 'renv::load(\"{r_project_dir}\"); source(\"{r_script_path}\")' {temp_file_path}"
        
        # Execute the command
        result = subprocess.run(
            run_r_script_cmd,
            shell=True,
            capture_output=True,
            text=True
        )
        
        # Clean up the temporary file
        os.unlink(temp_file_path)
        
        if result.returncode != 0:
            raise HTTPException(
                status_code=500,
                detail=f"Error running prediction script: {result.stderr}"
            )
        
        # Debug: Print the actual output from R
        print("R stdout:", result.stdout)
        print("R stderr:", result.stderr)
        
        # Parse the output from R script
        try:
            if not result.stdout.strip():
                raise HTTPException(
                    status_code=500,
                    detail="R script did not produce any output"
                )
            
            # Find the JSON part in the output
            output_lines = result.stdout.strip().split('\n')
            json_line = None
            for line in reversed(output_lines):  # Start from the end since JSON is likely the last line
                if line.startswith('{') and line.endswith('}'):
                    json_line = line
                    break
            
            if not json_line:
                raise HTTPException(
                    status_code=500,
                    detail="Could not find JSON output in R script response"
                )
            
            prediction_result = json.loads(json_line)
            return {
                "prediction": prediction_result["prediction"][0],
                "predicted_label": prediction_result["predicted_label"][0]
            }
        except (json.JSONDecodeError, KeyError, IndexError) as e:
            raise HTTPException(
                status_code=500,
                detail=f"Failed to parse prediction result from R script: {str(e)}\nR output: {result.stdout}"
            )
            
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/update_customer_prediction/{customer_id}")
async def update_customer_prediction(customer_id: int, username: str = Depends(verify_credentials)):
    """
    Get prediction for a customer and update their information in the database.
    Only runs prediction if the customer doesn't have existing predictions.
    """
    try:
        # Check if customer already has predictions
        conn = get_database_connection()
        cursor = conn.cursor()
        
        check_query = """
        SELECT predicted_score, predicted_label
        FROM customers
        WHERE rowid = ?
        """
        
        cursor.execute(check_query, (customer_id,))
        result = cursor.fetchone()
        
        if not result:
            raise HTTPException(
                status_code=404,
                detail=f"Customer with ID {customer_id} not found"
            )
            
        predicted_score, predicted_label = result
        
        # If customer already has predictions, return existing data
        if predicted_score is not None and predicted_label is not None:
            return {
                "message": "Customer already has predictions",
                "customer_id": customer_id,
                "prediction": {
                    "prediction": predicted_score,
                    "predicted_label": predicted_label
                }
            }
        
        # Get new prediction
        prediction_result = await predict_score(customer_id)
        
        # Update database with prediction results
        update_query = """
        UPDATE customers 
        SET 
            predicted_score = ?,
            predicted_label = ?,
            predicted_at = CURRENT_TIMESTAMP
        WHERE rowid = ?
        """
        
        cursor.execute(
            update_query,
            (
                prediction_result["prediction"],
                prediction_result["predicted_label"],
                customer_id
            )
        )
        
        conn.commit()
        
        return {
            "message": "Customer prediction updated successfully",
            "customer_id": customer_id,
            "prediction": prediction_result
        }
        
    except Exception as e:
        if 'conn' in locals():
            conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

@app.get("/predictions/{customer_id}", response_model=PredictionResponse)
async def get_prediction(customer_id: int, username: str = Depends(verify_credentials)):
    """
    Get prediction information for a specific customer.
    Returns the customer ID, prediction score, predicted label, and prediction explanation (currently NULL).
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()
        
        query = """
        SELECT 
            rowid,
            predicted_score,
            predicted_label
        FROM customers
        WHERE rowid = ?
        """
        
        cursor.execute(query, (customer_id,))
        result = cursor.fetchone()
        
        if not result:
            raise HTTPException(
                status_code=404,
                detail=f"Customer with ID {customer_id} not found"
            )
        
        return {
            "customer_id": result[0],
            "predicted_score": result[1],
            "predicted_label": result[2],
            "prediction_explanation": None  # Placeholder for future implementation
        }
    
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

@app.post("/customers/")
async def create_customer(customer: CreateCustomerRequest, username: str = Depends(verify_credentials)):
    """
    Create a new customer in the database.
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()

        # Construct the INSERT query dynamically from the model fields
        columns = ", ".join(customer.model_dump().keys())
        placeholders = ", ".join(["?"] * len(customer.model_dump()))
        
        query = f"""
        INSERT INTO customers ({columns}, created_at) 
        VALUES ({placeholders}, CURRENT_TIMESTAMP)
        """
        
        cursor.execute(query, tuple(customer.model_dump().values()))
        conn.commit()
        
        new_customer_id = cursor.lastrowid

        return {
            "message": "Customer created successfully",
            "customer_id": new_customer_id,
            "customer_data": customer.model_dump()
        }

    except Exception as e:
        if 'conn' in locals():
            conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))

    finally:
        if 'conn' in locals():
            conn.close()

@app.get("/customers_without_shap/")
async def get_customers_without_shap(username: str = Depends(verify_credentials)):
    """
    Get all customers that don't have SHAP values yet (has_shap = 0).
    Returns a list of customers with their ID and all necessary features for SHAP calculation.
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()
        
        # Get only necessary columns for SHAP calculation
        query = """
        SELECT 
            id,
            age,
            job,
            marital_status,
            education,
            has_default_credit,
            has_housing_loan,
            has_personal_loan,
            contact_type,
            last_contact_month,
            last_contact_day_of_week,
            campaign,
            last_contact_days,
            previous_number_of_contacts,
            previous_outcome,
            emp_var_rate,
            cons_price_idx,
            cons_conf_idx,
            euribor3m,
            nr_employed
        FROM customers
        WHERE has_shap = 0
        """
        
        cursor.execute(query)
        customers = cursor.fetchall()
        
        # Get column names
        columns = [description[0] for description in cursor.description]
        
        # Get reverse column mapping
        column_mapping = reverse_column_mapping()
        
        # Transform data to include mapped column names
        customer_list = []
        for customer in customers:
            customer_dict = dict(zip(columns, customer))
            transformed_data = {
                "id": customer_dict["id"]  # Use the correct id column
            }
            # Add mapped columns
            for db_col, csv_col in column_mapping.items():
                if db_col in customer_dict:
                    transformed_data[csv_col] = customer_dict[db_col]
            customer_list.append(transformed_data)
        
        return customer_list
    
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

@app.get("/calculate_shap/")
async def calculate_shap(username: str = Depends(verify_credentials)):
    """
    Calculate SHAP values for all customers that don't have them yet.
    Returns a list of customer IDs and their SHAP values.
    """
    try:
        # Get customers without SHAP values
        customers_data = await get_customers_without_shap()
        
        if not customers_data:
            return {"message": "No customers found without SHAP values"}
        
        # Create a temporary file to store the JSON data
        with tempfile.NamedTemporaryFile(mode='w', suffix='.json', delete=False) as temp_file:
            json.dump(customers_data, temp_file)
            temp_file_path = temp_file.name

        # Construct the path to the R script and project directory
        r_project_dir = os.path.join(ROOT_DIR.parent, 'R')
        r_script_path = os.path.join(r_project_dir, 'src', 'calculate_shap.R')
        
        # Run R script with renv::load() and pass the JSON file path as a command line argument
        run_r_script_cmd = f"Rscript -e 'renv::load(\"{r_project_dir}\"); source(\"{r_script_path}\")' {temp_file_path}"
        
        # Execute the command
        result = subprocess.run(
            run_r_script_cmd,
            shell=True,
            capture_output=True,
            text=True
        )
        
        # Clean up the temporary file
        os.unlink(temp_file_path)
        
        if result.returncode != 0:
            raise HTTPException(
                status_code=500,
                detail=f"Error running SHAP calculation script: {result.stderr}"
            )
        
        # Debug: Print the actual output from R
        print("R stdout:", result.stdout)
        print("R stderr:", result.stderr)
        
        # Parse the output from R script
        try:
            if not result.stdout.strip():
                raise HTTPException(
                    status_code=500,
                    detail="R script did not produce any output"
                )
            
            # Find the JSON part in the output
            output_lines = result.stdout.strip().split('\n')
            json_line = None
            for line in reversed(output_lines):  # Start from the end since JSON is likely the last line
                if line.startswith('[') and line.endswith(']'):  # Changed to look for array
                    json_line = line
                    break
            
            if not json_line:
                raise HTTPException(
                    status_code=500,
                    detail="Could not find JSON output in R script response"
                )
            
            shap_results = json.loads(json_line)
            return {
                "results": shap_results  # Return the array directly as results
            }
            
        except (json.JSONDecodeError, KeyError, IndexError) as e:
            raise HTTPException(
                status_code=500,
                detail=f"Failed to parse SHAP results from R script: {str(e)}\nR output: {result.stdout}"
            )
            
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/update_shap_values/")
async def update_shap_values(username: str = Depends(verify_credentials)):
    """
    Calculate and update SHAP values for all customers that don't have them yet.
    This endpoint will:
    1. Get customers without SHAP values
    2. Calculate SHAP values using R script
    3. Store the results in the database
    """
    try:
        # First, calculate SHAP values
        shap_calculation = await calculate_shap()
        
        if "message" in shap_calculation:
            return shap_calculation  # Return early if no customers need SHAP values
        
        shap_results = shap_calculation["results"]
        
        # Get reverse column mapping
        column_mapping = reverse_column_mapping()
        
        # Now store the results in the database
        conn = get_database_connection()
        cursor = conn.cursor()
        
        updated_customers = set()  # Track unique customers updated
        
        for result in shap_results:
            customer_id = result.get("id")
            
            if not customer_id:
                continue
                
            # Insert each feature's SHAP value as a separate record
            insert_query = """
            INSERT INTO shap_values (customer_id, feature_name, shap_value)
            VALUES (?, ?, ?)
            """
            
            # Insert each feature's SHAP value
            for db_col, shap_value in result.items():
                if db_col != "id":  # Skip the id field
                    # Convert database column name to CSV column name
                    csv_col = next((k for k, v in column_mapping.items() if v == db_col), db_col)
                    cursor.execute(
                        insert_query,
                        (customer_id, csv_col, shap_value)
                    )
                    updated_customers.add(customer_id)
            
            # Update the customer's has_shap flag
            update_query = """
            UPDATE customers 
            SET 
                has_shap = 1,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = ?
            """
            
            cursor.execute(update_query, (customer_id,))
        
        conn.commit()
        
        return {
            "message": "SHAP values calculated and updated successfully",
            "updated_customers": len(updated_customers)
        }
        
    except Exception as e:
        if 'conn' in locals():
            conn.rollback()
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

@app.get("/customers/{customer_id}/shap_values/", response_model=List[ShapValueResponse])
async def get_customer_shap_values(customer_id: int, username: str = Depends(verify_credentials)):
    """
    Get SHAP values for a specific customer.
    Returns a list of features and their corresponding SHAP values.
    """
    try:
        conn = get_database_connection()
        cursor = conn.cursor()
        
        # First check if customer exists and has SHAP values
        check_query = """
        SELECT has_shap
        FROM customers
        WHERE id = ?
        """
        
        cursor.execute(check_query, (customer_id,))
        result = cursor.fetchone()
        
        if not result:
            raise HTTPException(
                status_code=404,
                detail=f"Customer with ID {customer_id} not found"
            )
            
        if not result[0]:  # has_shap is False
            raise HTTPException(
                status_code=404,
                detail=f"Customer with ID {customer_id} does not have SHAP values yet"
            )
        
        # Get SHAP values for the customer
        query = """
        SELECT feature_name, shap_value
        FROM shap_values
        WHERE customer_id = ?
        ORDER BY feature_name
        """
        
        cursor.execute(query, (customer_id,))
        shap_values = cursor.fetchall()
        
        # Convert to list of dictionaries
        shap_list = []
        for feature_name, shap_value in shap_values:
            shap_list.append({
                "feature_name": feature_name,
                "shap_value": shap_value
            })
        
        return shap_list
    
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))
    
    finally:
        if 'conn' in locals():
            conn.close()

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
