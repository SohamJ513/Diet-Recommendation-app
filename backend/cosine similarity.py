import pandas as pd
from sklearn.preprocessing import StandardScaler
from sklearn.metrics.pairwise import cosine_similarity

# Load preprocessed dataset
df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/INDB_processed_output.csv")  # Ensure correct file path

# Select nutritional columns for similarity calculation
nutritional_features = ["energy_kcal", "carb_g", "protein_g", "fat_g", "fibre_g"]

# Normalize the data using StandardScaler
scaler = StandardScaler()
X_scaled = scaler.fit_transform(df[nutritional_features])

# Convert to DataFrame
X_scaled_df = pd.DataFrame(X_scaled, columns=nutritional_features, index=df["food_name"])

# Compute cosine similarity
similarity_matrix = cosine_similarity(X_scaled_df)

# Convert to DataFrame for readability
similarity_df = pd.DataFrame(similarity_matrix, index=df["food_name"], columns=df["food_name"])

# Function to recommend similar foods
def recommend_similar_food(food_name, top_n=5):
    if food_name not in similarity_df.index:
        return "Food item not found!"
    
    # Get similarity scores
    sim_scores = similarity_df[food_name].sort_values(ascending=False)[1:top_n+1]  # Skip self
    return sim_scores

# Example: Get 5 similar foods for "Paneer Tikka"
recommendations = recommend_similar_food("Poori", top_n=5)
print(recommendations)
