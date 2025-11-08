import pandas as pd
import numpy as np

# Load processed food dataset
df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/INDB_processed_output.csv")

# Generate synthetic user-food ratings
np.random.seed(42)  # Ensure reproducibility
users = [f"User_{i}" for i in range(1, 101)]  # 100 users
foods = df["food_name"].unique()

# Create a synthetic ratings DataFrame
ratings_data = []
for user in users:
    sampled_foods = np.random.choice(foods, size=np.random.randint(5, 15), replace=False)
    for food in sampled_foods:
        rating = np.random.randint(1, 6)  # Ratings from 1 to 5
        ratings_data.append((user, food, rating))

ratings_df = pd.DataFrame(ratings_data, columns=["user_id", "food_name", "rating"])

# Save synthetic ratings data
ratings_df.to_csv("synthetic_user_food_ratings.csv", index=False)
print("✅ Synthetic user-food interaction data generated!")
