from flask import Flask, request, jsonify
from flask_cors import CORS
from transformers import AutoTokenizer, AutoModelForSequenceClassification
import torch
import firebase_admin
from firebase_admin import credentials, firestore
from textblob import TextBlob
import datetime
import statistics
import logging
import json 


app = Flask(__name__)
CORS(app)
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("auto_sentiment_server")


if not firebase_admin._apps:
    
    try:
        cred = credentials.Certificate("firebase_key.json")
        firebase_admin.initialize_app(cred)
        logger.info("✅ Firebase initialized.")
    except Exception as e:
        logger.error(f"❌ Error initializing Firebase. Ensure firebase_key.json is correct: {e}")

db = firestore.client()


logger.info("Loading transformer model...")
try:
    model_name = "cardiffnlp/twitter-roberta-base-sentiment-latest"
    tokenizer = AutoTokenizer.from_pretrained(model_name)
    model = AutoModelForSequenceClassification.from_pretrained(model_name)
    model.eval()
    logger.info("✅ Transformer model loaded successfully!")
except Exception as e:
    logger.warning(f"❌ Error loading RoBERTa model: {e}. Falling back to TextBlob only.")
    model, tokenizer = None, None


def analyze_sentiment(text):
    """Runs sentiment analysis using RoBERTa (fallback to TextBlob)."""
    if not text.strip():
        return 0.0

    try:
        # RoBERTa Model Analysis
        if model and tokenizer:
            inputs = tokenizer(text, return_tensors="pt", truncation=True, padding=True)
            with torch.no_grad():
                outputs = model(**inputs)
                scores = torch.nn.functional.softmax(outputs.logits, dim=-1)
                probs = scores[0].tolist()
                # Sentiment Score: Positive (index 2) - Negative (index 0)
                sentiment_score = probs[2] - probs[0] 
                return float(sentiment_score)
        else:
            # TextBlob Fallback
            return float(TextBlob(text).sentiment.polarity)
    except Exception as e:
        logger.warning(f"Sentiment analysis failed ({e}). Falling back to TextBlob.")
        return float(TextBlob(text).sentiment.polarity)

def fetch_journal_text(user_id):
    """Concatenates recent journal text for sentiment analysis."""
    # Note: Using .stream() is better for large collections than .get()
    entries = db.collection("users").document(user_id).collection("journal").stream()
    # Prioritize 'text' or 'content' fields
    text_data = " ".join(
        [e.to_dict().get("text", e.to_dict().get("content", "")) for e in entries]
    )
    return text_data.strip()

def fetch_mood_history(user_id):
    """Averages mood scores from history, normalized to [-1, 1]."""
    mood_entries = db.collection("users").document(user_id).collection("mood_history").stream()
    values = []
    # Map 0-4 scale from Flutter: 0->-1, 1->-0.5, 2->0, 3->0.5, 4->1
    for m in mood_entries:
        data = m.to_dict()
        mood_value = data.get("mood_value", 2) # Default to Neutral (2)
        try:
            norm = (int(mood_value) - 2.0) / 2.0
            values.append(norm)
        except:
            continue
    return statistics.mean(values) if values else 0.0

def fetch_assessment_score(user_id):
    """Gets latest assessment score, normalized to [-1, 1] (where high score is good)."""
    assess_ref = (
        db.collection("users")
        .document(user_id)
        .collection("assessments")
        .order_by("time", direction=firestore.Query.DESCENDING)
        .limit(1)
        .stream()
    )
    for record in assess_ref:
        data = record.to_dict()
        score = data.get("total_score", 0) # total_score is 0-12 scale (0=best, 12=worst)
        
        # Normalize: Map 0 (best) -> 1.0; 12 (worst) -> -1.0
        # (12 - score) / 12 * 2 - 1 is incorrect because we need a linear map.
        # New normalization: score_normalized = 1 - (score / 6)
        # 0 -> 1.0 (Best)
        # 6 -> 0.0 (Neutral)
        # 12 -> -1.0 (Worst)
        
        normalized_score = 1.0 - (min(max(score, 0), 12) / 6.0) 
        return float(round(normalized_score, 3))
    return 0.0

def generate_habits_from_score(overall_score: float) -> list[str]:
    """
    Generate a list of suggested habits based on the overall wellness score.
    """
    habits = []
    
    
    if overall_score < -0.4:
        habits.extend([
            "5-minute Mindful Breathing Session",
            "Reach out to one trusted friend or family member",
            "List 3 things you are grateful for today",
        ])
    
    
    elif overall_score < -0.2:
        habits.extend([
            "Journal: Write for 5 minutes about a core emotion",
            "Physical Activity: Take a 10-minute walk outside",
            "Listen to Soothing Background Audio",
        ])

    
    elif overall_score < 0.3:
        habits.extend([
            "Daily Mood Check-in and reflection",
            "Practice Box Breathing (4-4-4-4)",
            "Review your goals and plan one small step",
        ])

    
    else:
        habits.extend([
            "Explore a new Mindfulness/Meditation Technique",
            "Log your daily accomplishments (big or small)",
            "Set a positive intention for the next day",
        ])
    
    
    return list(set(habits))[:3] # Limit to top 3 unique habits


def generate_advice(overall_score, sentiment_score, mood_score, assess_score):
    """
    Convert combined overall score into detailed, multi-line advice.
    """
    base_advice = ""
    
    if overall_score > 0.3:
        base_advice = "You're doing great 🌱! Your overall wellness score is high. Keep nurturing your well-being by maintaining your current positive habits and looking for new ways to grow."
    elif overall_score > -0.2:
        base_advice = "You seem balanced 💭. This is a good time to build resilience. Consistency in your practices will help you stay steady during stressful times. Focus on mindful pauses throughout your day."
    else:
        base_advice = "You might be struggling a bit 🌤️. Remember, it's okay to feel this way. The goal now is gentle self-care and kindness. Focus on rest and reaching out to your support system or a professional."

    
    if sentiment_score < -0.2 and mood_score > 0.2:
        base_advice += "\n\nNote: Your *journal entries* show more negativity than your mood logs. Try using your journal to fully process those underlying feelings. Don't suppress them!"
    elif mood_score < -0.2 and sentiment_score > 0.2:
        base_advice += "\n\nNote: Your *mood history* is lower than your journal sentiment. Ensure you are logging your mood accurately throughout the day—not just at the end."
    elif assess_score < 0:
         base_advice += "\n\nSuggestion: Your latest wellness check indicates areas that need focus. Prioritize the recommended habits to address those specific concerns."
        
    analysis_breakdown = (
        f"Journal Sentiment: {sentiment_score:.2f} | "
        f"Mood History Avg: {mood_score:.2f} | "
        f"Latest Assessment: {assess_score:.2f}"
    )
        
    return base_advice + "\n\n--- Analysis Breakdown ---\n" + analysis_breakdown


def run_analysis_for_user(user_id):
    """Combines journal, mood, and assessment data for complete analysis and saves results."""
    journal_text = fetch_journal_text(user_id)
    mood_score = fetch_mood_history(user_id)
    assess_score = fetch_assessment_score(user_id)

    if not journal_text and abs(mood_score) < 1e-9 and abs(assess_score) < 1e-9:
        logger.warning(f"No data found for {user_id}")
        return {"status": "no_data", "message": "No user data found for analysis."}

    # Calculate Sentiment: Only analyze if there's text
    sentiment_score = analyze_sentiment(journal_text) if journal_text else 0.0
    
    # Calculate Overall Score: Journal (50%), Mood (30%), Assessment (20%)
    overall_score = round((sentiment_score * 0.5) + (mood_score * 0.3) + (assess_score * 0.2), 3)
    
    advice = generate_advice(overall_score, sentiment_score, mood_score, assess_score)
    habits = generate_habits_from_score(overall_score) 

    # Save to Firestore under suggestions/latest
    suggestion_doc = {
        "time": datetime.datetime.now(),
        "sentiment_score": sentiment_score,
        "mood_score": mood_score,
        "assessment_score": assess_score,
        "overall_score": overall_score,
        "advice": advice,
        "suggested_habits": habits, 
        "source": "AI Emotional Wellness Engine"
    }

    try:
        db.collection("users").document(user_id).collection("suggestions").document("latest").set(suggestion_doc)
        logger.info(f"Saved enhanced suggestion for user {user_id}")
    except Exception as e:
        logger.error(f"Failed to save suggestion: {e}")
        return {"status": "error", "message": f"Failed to save suggestion: {e}"}


    result = {"status": "success", "user_id": user_id, **suggestion_doc}
    logger.info(f"✅ Analysis complete for {user_id}: {result['overall_score']}")
    return result


@app.route("/", methods=["GET"])
def home():
    return jsonify({"message": "🌼 AI Emotional Wellness Engine is running!"})

@app.route("/analyze", methods=["POST"])
def analyze_user():
    try:
        data = request.get_json()
        user_id = data.get("user_id")
        if not user_id:
            return jsonify({"error": "Missing user_id"}), 400

        result = run_analysis_for_user(user_id)
        return jsonify(result), 200
    except Exception as e:
        logger.error(f"Error in /analyze: {e}")
        return jsonify({"error": str(e)}), 500

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)