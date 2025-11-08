import pandas as pd

# Load the preprocessed dataset
df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/INDB_processed_output.csv")

# Display basic info
print(df.info())

# Show first few rows
print(df.head())

# Check for missing values
print(df.isnull().sum())

# Drop rows with missing values (if found)
df = df.dropna()

# Select numeric columns for training
features = ["energy_kcal", "carb_g", "protein_g", "fat_g", "fibre_g", 
            "unit_serving_energy_kcal", "unit_serving_carb_g", 
            "unit_serving_protein_g", "unit_serving_fat_g", "unit_serving_fibre_g"]

X = df[features]  # Feature matrix

# Display feature statistics
print(X.describe())

from sklearn.preprocessing import StandardScaler

# Initialize scaler
scaler = StandardScaler()

# Normalize the feature matrix
X_scaled = scaler.fit_transform(X)

# Convert back to DataFrame
X_scaled_df = pd.DataFrame(X_scaled, columns=features)

# Show sample
print(X_scaled_df.head())

from sklearn.preprocessing import LabelEncoder

# Encode 'servings_unit' (if categorical)
label_encoder = LabelEncoder()
df["servings_unit_encoded"] = label_encoder.fit_transform(df["servings_unit"])

# Add to the feature matrix
X_scaled_df["servings_unit_encoded"] = df["servings_unit_encoded"]

# Check final processed data
print(X_scaled_df.head())
