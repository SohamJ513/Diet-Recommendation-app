import pandas as pd

def preprocess_indb(input_path, output_path):
    # Load dataset
    df = pd.read_excel(input_path, sheet_name="Sheet1")
    
    # Select relevant columns
    selected_columns = [
        "food_name", "primarysource", "energy_kcal", "carb_g", "protein_g", "fat_g", "fibre_g",
        "unit_serving_energy_kcal", "unit_serving_carb_g", "unit_serving_protein_g", "unit_serving_fat_g",
        "unit_serving_fibre_g", "servings_unit"
    ]
    df = df[selected_columns]
    
    # Drop rows with missing values
    df = df.dropna()
    
    # Save processed dataset
    df.to_csv(output_path, index=False)
    
    print(f"Preprocessed dataset saved to {output_path}")

# Example usage
input_file = "C:/Users/Soham Jathar/Downloads/Anuvaad_INDB_2024.11.xlsx"
output_file = "C:/Users/Soham Jathar/Downloads/INDB_processed_output.csv"
preprocess_indb(input_file, output_file)
