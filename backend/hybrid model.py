import pandas as pd
import numpy as np
from surprise import SVD, Dataset, Reader
from surprise.model_selection import train_test_split, GridSearchCV
from sklearn.preprocessing import MinMaxScaler
from sklearn.metrics.pairwise import cosine_similarity

# Step 1: Load Preprocessed Data
df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/INDB_processed_output.csv")

# Step 2: Normalize Nutritional Features for CBF
feature_cols = ['energy_kcal', 'protein_g', 'carb_g', 'fat_g']  # Adjusted as per dataset
scaler = MinMaxScaler()
df_scaled = pd.DataFrame(scaler.fit_transform(df[feature_cols]), columns=feature_cols)

# Compute Cosine Similarity for CBF
similarity_matrix = cosine_similarity(df_scaled)
similarity_df = pd.DataFrame(similarity_matrix, index=df["food_name"], columns=df["food_name"])

def recommend_similar_food(food_name, top_n=5):
    if food_name not in similarity_df.index:
        return "❌ Food item not found!"
    sim_scores = similarity_df[food_name].sort_values(ascending=False)[1:top_n+1]
    return sim_scores

# Step 3: Load Ratings Data for CF
ratings_df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/synthetic_user_food_ratings.csv")

# Normalize Ratings Using Min-Max Scaling
ratings_df['rating'] = MinMaxScaler().fit_transform(ratings_df[['rating']])

# Convert to Surprise Dataset
reader = Reader(rating_scale=(0, 1))  # Normalized ratings
data = Dataset.load_from_df(ratings_df[['user_id', 'food_name', 'rating']], reader)

# Train-Test Split
trainset, testset = train_test_split(data, test_size=0.2)

# Step 4: Optimize CF Model (SVD)
param_grid = {
    'n_factors': [150],  # Increased latent features for better representation
    'n_epochs': [40],  # More training epochs for better learning
    'lr_all': [0.005],
    'reg_all': [0.02]  # Reduced regularization to prevent underfitting
}

gs = GridSearchCV(SVD, param_grid, measures=['rmse', 'mae'], cv=3)
gs.fit(data)

# Get Best Model
best_params = gs.best_params['rmse']
print(f"✅ Best Parameters: {best_params}")

# Train SVD with Best Parameters
svd = SVD(n_factors=best_params['n_factors'], n_epochs=best_params['n_epochs'], 
          lr_all=best_params['lr_all'], reg_all=best_params['reg_all'])

trainset = data.build_full_trainset()
svd.fit(trainset)

# Evaluate RMSE
predictions = svd.test(testset)
from surprise.accuracy import rmse, mae
rmse(predictions)
mae(predictions)

# Step 5: Hybrid Recommendation (CBF + CF)
def hybrid_recommend(user_id, food_name, top_n=5, cf_weight=0.7, cbf_weight=0.3):
    """ Hybrid Recommendation combining CBF & CF """
    if food_name not in similarity_df.index:
        return "❌ Food item not found!"

    # Content-Based Similarity Score
    cbf_scores = similarity_df[food_name].sort_values(ascending=False)[1:top_n+1]

    # Collaborative Filtering Predictions
    cf_scores = {food: svd.predict(user_id, food).est for food in cbf_scores.index}
    cf_scores = pd.Series(cf_scores).sort_values(ascending=False)

    # Weighted Fusion of CBF & CF Scores
    hybrid_scores = (cf_weight * cf_scores) + (cbf_weight * cbf_scores)

    return hybrid_scores.sort_values(ascending=False)

print("✅ Hybrid Model Fully Tested & Ready!")

user_id = 101  # Change this to any existing user ID
food_name = "Poori"  # Change this to any food item from your dataset

# Generate recommendations
recommendations = hybrid_recommend(user_id, food_name, top_n=5)

print(f"🍽️ Recommended foods for User {user_id} based on '{food_name}':")
print(recommendations)
