import pandas as pd
from surprise import SVD
from surprise import Dataset, Reader
from surprise.model_selection import train_test_split
from surprise import accuracy

# Load synthetic ratings dataset
ratings_df = pd.read_csv("C:/Users/Soham Jathar/Desktop/Flutter project/data/synthetic_user_food_ratings.csv")

# Define Reader format (rating scale 1-5)
reader = Reader(rating_scale=(1, 5))

# Load dataset into Surprise format
data = Dataset.load_from_df(ratings_df[["user_id", "food_name", "rating"]], reader)

# Split dataset into train & test
trainset, testset = train_test_split(data, test_size=0.2, random_state=42)

# Train the SVD model
model = SVD()
model.fit(trainset)

# Evaluate on test data
predictions = model.test(testset)
rmse = accuracy.rmse(predictions)
print(f"✅ Model Trained! RMSE: {rmse:.4f}")
