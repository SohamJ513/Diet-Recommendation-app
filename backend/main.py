import os
import pandas as pd
import numpy as np
from fastapi import FastAPI, Depends, HTTPException, status, Form
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from jose import JWTError, jwt
from datetime import datetime, timedelta
from surprise import SVD, Dataset, Reader
from surprise.model_selection import train_test_split, GridSearchCV
from sklearn.preprocessing import MinMaxScaler
from sqlalchemy import create_engine, Column, Integer, String, Float, Date
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session
from typing import List, Optional, Dict
from passlib.hash import pbkdf2_sha256
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import logging
import random
from collections import deque

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Database Setup
SQLALCHEMY_DATABASE_URL = "sqlite:///./diet_recommendation.db"
engine = create_engine(SQLALCHEMY_DATABASE_URL, connect_args={"check_same_thread": False})
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# User Model
class User(Base):
    __tablename__ = "users"
    id = Column(Integer, primary_key=True, index=True)
    username = Column(String, unique=True, index=True)
    hashed_password = Column(String)

# Water Intake Model (NEW)
class WaterIntake(Base):
    __tablename__ = "water_intake"
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, index=True)
    glasses = Column(Integer)
    date = Column(Date, index=True)

# Create tables
Base.metadata.create_all(bind=engine)

app = FastAPI()

# CORS Middleware
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Dependency to get database session
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# JWT Configuration
SECRET_KEY = os.getenv("SECRET_KEY", "your-secret-key-here")
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = 30
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="token")

# Security helpers
def create_access_token(data: dict, expires_delta: timedelta = None):
    to_encode = data.copy()
    expire = datetime.utcnow() + (expires_delta or timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES))
    to_encode.update({"exp": expire})
    return jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)

def verify_password(plain_password: str, hashed_password: str) -> bool:
    return pbkdf2_sha256.verify(plain_password, hashed_password)

def get_password_hash(password: str) -> str:
    return pbkdf2_sha256.hash(password)

def get_user_by_username(db: Session, username: str) -> Optional[User]:
    return db.query(User).filter(User.username == username).first()

async def get_current_user(token: str = Depends(oauth2_scheme), db: Session = Depends(get_db)):
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        username: str = payload.get("sub")
        if username is None:
            raise credentials_exception
    except JWTError:
        raise credentials_exception
    
    user = get_user_by_username(db, username)
    if user is None:
        raise credentials_exception
    return user

# Pydantic Models
class SignupRequest(BaseModel):
    username: str
    password: str

class Token(BaseModel):
    access_token: str
    token_type: str

class UserInput(BaseModel):
    age: int
    weight: float
    height: float
    activity_status: str
    medical_conditions: Optional[List[str]] = []

class RecommendationResponse(BaseModel):
    food_name: str
    energy_kcal: float
    score: float

class MealPlanRequest(BaseModel):
    days: int = 7
    meals_per_day: int = 3
    user_input: UserInput

class FeedbackRequest(BaseModel):
    food_name: str
    liked: bool
    suggested_better: Optional[str] = None

# NEW: Water Intake Models
class WaterIntakeRequest(BaseModel):
    glasses: int

class WaterIntakeResponse(BaseModel):
    date: str
    glasses: int
    goal: int = 8

# Nutritional Scoring Constants
IDEAL_PROTEIN = 25  # grams
IDEAL_FIBER = 10    # grams
MAX_SUGAR_PENALTY = 15  # grams
MAX_SATFAT_PENALTY = 8  # grams

def calculate_nutrition_score(food: pd.Series) -> float:
    """Calculates base nutritional quality (0-1 scale)"""
    protein_score = min(food['protein_g'] / IDEAL_PROTEIN, 1.0)
    fiber_score = min(food['fibre_g'] / IDEAL_FIBER, 1.0)
    return (protein_score * 0.6) + (fiber_score * 0.4)

def apply_medical_scores(food: pd.Series, conditions: List[str]) -> float:
    score = 1.0  # Neutral base
    if "Diabetes" in conditions:
        sugar_penalty = min(food.get('sugar_g', 0) / MAX_SUGAR_PENALTY, 1.0)
        score *= 1 - sugar_penalty
    if "Heart Disease" in conditions:
        satfat_penalty = min(food.get('saturated_fat_g', 0) / MAX_SATFAT_PENALTY, 1.0)
        score *= 1 - satfat_penalty
    return score

# Load and preprocess data
def load_data():
    try:
        indb_path = r"C:\Users\Soham Jathar\Desktop\Flutter project\data\INDB_processed_output.csv"
        df = pd.read_csv(indb_path)
        
        # Enhanced feature engineering
        df['protein_ratio'] = df['protein_g'] / (df['carb_g'] + df['fat_g'] + 1)
        df['nutrient_density'] = (df['protein_g'] + df['fibre_g']) / df['energy_kcal']
        
        ratings_path = r"C:\Users\Soham Jathar\Desktop\Flutter project\data\synthetic_user_food_ratings.csv"
        ratings_df = pd.read_csv(ratings_path)
        ratings_df['rating'] = MinMaxScaler().fit_transform(ratings_df[['rating']])
        
        logger.info(f"Loaded {len(df)} foods and {len(ratings_df)} ratings")
        return df, ratings_df
    except Exception as e:
        logger.error(f"Data loading failed: {str(e)}")
        raise HTTPException(status_code=500, detail="Data loading failed")

# Initialize data and model
try:
    df, ratings_df = load_data()
    reader = Reader(rating_scale=(0, 1))
    data = Dataset.load_from_df(ratings_df[['user_id', 'food_name', 'rating']], reader)
    
    svd = SVD(n_factors=100, n_epochs=50, lr_all=0.005, reg_all=0.01)
    trainset = data.build_full_trainset()
    svd.fit(trainset)
    logger.info("Model training completed")
except Exception as e:
    logger.error(f"Model init failed: {str(e)}")
    raise HTTPException(status_code=500, detail="Model initialization failed")

def hybrid_recommend(
    user_id: str,
    age: int,
    weight: float,
    height: float,
    activity_status: str,
    medical_conditions: List[str],
    top_n: int = 15,
    recent_foods: List[str] = None
) -> List[dict]:
    try:
        daily_calories = (10 * weight + 6.25 * height - 5 * age + 5) * {
            "Sedentary": 1.2,
            "Lightly Active": 1.375,
            "Moderately Active": 1.55,
            "Very Active": 1.725,
            "Extra Active": 1.9
        }.get(activity_status, 1.2)

        user_int = int(user_id) if user_id.isdigit() else abs(hash(user_id)) % (10**8)
        
        foods = df.copy()
        foods['cf_score'] = foods['food_name'].apply(
            lambda x: svd.predict(user_int, x).est
        ).clip(0, 1)
        
        foods['nutri_score'] = foods.apply(calculate_nutrition_score, axis=1)
        foods['medical_score'] = apply_medical_scores(foods, medical_conditions)
        
        foods['final_score'] = (
            0.35 * foods['nutri_score'] +
            0.3 * foods['medical_score'] +
            0.25 * foods['cf_score'] +
            0.1 * (1 - foods['energy_kcal'] / daily_calories)
        )
        
        if recent_foods:
            foods.loc[foods['food_name'].isin(recent_foods), 'final_score'] *= 0.85
        
        top_foods = foods.nlargest(top_n * 3, 'final_score')
        recommendations = top_foods.sample(n=min(top_n, len(top_foods)), 
                                         weights='final_score',
                                         replace=False)
        
        return recommendations[
            ['food_name', 'energy_kcal', 'final_score']
        ].to_dict('records')
        
    except Exception as e:
        logger.error(f"Recommendation failed: {str(e)}")
        raise HTTPException(status_code=500, detail="Recommendation generation failed")

# NEW: Water Intake Endpoints
@app.post("/water-intake", response_model=WaterIntakeResponse)
async def log_water_intake(
    request: WaterIntakeRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Log or update today's water intake"""
    today = datetime.now().date()
    
    # Check for existing entry
    existing = db.query(WaterIntake).filter(
        WaterIntake.user_id == current_user.id,
        WaterIntake.date == today
    ).first()
    
    if existing:
        existing.glasses = request.glasses
    else:
        new_entry = WaterIntake(
            user_id=current_user.id,
            glasses=request.glasses,
            date=today
        )
        db.add(new_entry)
    
    db.commit()
    
    return {
        "date": today.isoformat(),
        "glasses": request.glasses
    }

@app.get("/water-intake", response_model=WaterIntakeResponse)
async def get_water_intake(
    date: Optional[str] = None,  # YYYY-MM-DD format
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Get water intake for a specific date (defaults to today)"""
    query_date = datetime.strptime(date, "%Y-%m-%d").date() if date else datetime.now().date()
    
    entry = db.query(WaterIntake).filter(
        WaterIntake.user_id == current_user.id,
        WaterIntake.date == query_date
    ).first()
    
    return {
        "date": query_date.isoformat(),
        "glasses": entry.glasses if entry else 0
    }

# Authentication Endpoints (existing)
@app.post("/token", response_model=Token)
async def login_for_access_token(
    form_data: OAuth2PasswordRequestForm = Depends(),
    db: Session = Depends(get_db)
):
    user = get_user_by_username(db, form_data.username)
    if not user or not verify_password(form_data.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect username or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    
    access_token_expires = timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    access_token = create_access_token(
        data={"sub": user.username}, expires_delta=access_token_expires
    )
    return {"access_token": access_token, "token_type": "bearer"}

@app.post("/signup")
async def create_user(
    user_data: SignupRequest,
    db: Session = Depends(get_db)
):
    existing_user = get_user_by_username(db, user_data.username)
    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Username already registered",
        )
    
    hashed_password = get_password_hash(user_data.password)
    db_user = User(username=user_data.username, hashed_password=hashed_password)
    db.add(db_user)
    db.commit()
    db.refresh(db_user)
    
    return {"message": "User created successfully", "username": user_data.username}

# Application Endpoints (existing)
@app.post("/generate_meal_plan", response_model=List[Dict[str, object]])
async def generate_meal_plan(
    request: MealPlanRequest,
    current_user: User = Depends(get_current_user)
):
    """Generate personalized meal plan with variety"""
    try:
        plan = []
        recent_foods = deque(maxlen=15)
        
        for day in range(1, request.days + 1):
            meals = []
            for _ in range(request.meals_per_day):
                recs = hybrid_recommend(
                    str(current_user.id),
                    request.user_input.age,
                    request.user_input.weight,
                    request.user_input.height,
                    request.user_input.activity_status,
                    request.user_input.medical_conditions or [],
                    top_n=15,
                    recent_foods=list(recent_foods))
                if recs:
                    meal = random.choices(
                        recs,
                        weights=[r['final_score'] for r in recs],
                        k=1
                    )[0]
                    meals.append(meal)
                    recent_foods.append(meal['food_name'])
            
            plan.append({
                "day": day,
                "meals": meals,
                "total_calories": sum(m['energy_kcal'] for m in meals)
            })
        
        return plan
    except Exception as e:
        logger.error(f"Meal plan failed: {str(e)}")
        raise HTTPException(status_code=500, detail="Meal plan generation failed")

@app.post("/feedback")
async def record_feedback(
    feedback: FeedbackRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """Store user feedback to improve recommendations"""
    try:
        logger.info(f"User {current_user.id} feedback: {feedback}")
        return {"status": "success"}
    except Exception as e:
        raise HTTPException(status_code=400, detail=str(e))

# Test endpoint
@app.get("/test-connection")
async def test_connection():
    return {"status": "OK", "message": "Backend is reachable"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="127.0.0.1", port=8000)
