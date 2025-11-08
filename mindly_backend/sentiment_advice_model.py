# sentiment_advice_model.py
import firebase_admin
from firebase_admin import credentials, firestore
from textblob import TextBlob
import datetime
import statistics
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("sentiment_advice_model")


if not firebase_admin._apps:
    cred = credentials.Certificate("firebase_key.json")  
    firebase_admin.initialize_app(cred)

db = firestore.client()



def analyze_sentiment_text(text: str) -> float:
    """
    Return polarity in range [-1.0, 1.0] using TextBlob.
    """
    if not text:
        return 0.0
    try:
        polarity = TextBlob(text).sentiment.polarity
        return float(polarity)
    except Exception as e:
        logger.exception("TextBlob sentiment error: %s", e)
        return 0.0

def generate_advice_from_score(overall_score: float) -> str:
    """
    Convert combined overall score into human advice.
    """
    if overall_score > 0.3:
        return "You're doing well 🌱 — your recent entries and moods show positivity. Keep supporting your wellbeing!"
    elif overall_score > -0.2:
        return "You seem fairly balanced 💭. Try journaling or mindful breathing to stay resilient."
    else:
        return "You might be struggling a bit 🌤️ — consider reaching out to someone you trust or practicing calming activities."



def fetch_journal_text(user_id: str) -> str:
    """
    Concatenate textual content from user's journal subcollection.
    Supports fields: 'content', 'text', 'body', 'title' (fallback).
    """
    try:
        journal_ref = db.collection("users").document(user_id).collection("journal")
        docs = journal_ref.stream()
    except Exception as e:
        logger.exception("Error reading journal collection: %s", e)
        return ""

    pieces = []
    for d in docs:
        data = d.to_dict() or {}
        # prefer content/text/body fields
        text = None
        for key in ("content", "text", "body"):
            if key in data and isinstance(data[key], str) and data[key].strip():
                text = data[key].strip()
                break
        if not text:
            # fallback to title (short) if present
            title = data.get("title")
            if isinstance(title, str) and title.strip():
                text = title.strip()
        if text:
            pieces.append(text)
    return " ".join(pieces).strip()

def fetch_mood_history_score(user_id: str) -> float:
    """
    Convert mood_history to a single averaged numeric score in [-1,1].
    Supports numeric 'mood_value' field or textual 'mood' labels.
    """
    try:
        mood_ref = db.collection("users").document(user_id).collection("mood_history")
        docs = mood_ref.stream()
    except Exception as e:
        logger.exception("Error reading mood_history: %s", e)
        return 0.0

    values = []
    # map textual moods to numeric
    mood_map = {
        "very happy": 1.0, "very_happy": 1.0, "v. happy": 1.0, "v happy": 1.0, "veryhappy": 1.0,
        "happy": 0.75, "calm": 0.5, "neutral": 0.0, "sad": -0.75, "very sad": -1.0, "angry": -0.9
    }
    for d in docs:
        data = d.to_dict() or {}
        # numeric value first
        mv = data.get("mood_value") or data.get("value") or data.get("mood_value_numeric")
        if isinstance(mv, (int, float)):
            # normalize assuming typical scale 0..4 or 1..5 — try to center to -1..1
            # if value looks like 0..4, map: 0->-1, 2->0, 4->1
            try:
                num = float(mv)
                if 0 <= num <= 4:
                    norm = (num - 2.0) / 2.0  # -1..1
                elif 1 <= num <= 5:
                    norm = (num - 3.0) / 2.0
                else:
                    # if already -1..1
                    norm = max(min(num, 1.0), -1.0)
                values.append(norm)
                continue
            except Exception:
                pass

        # textual mood
        mood_text = (data.get("mood") or "").strip().lower()
        if mood_text:
            mapped = mood_map.get(mood_text)
            if mapped is not None:
                values.append(mapped)
            else:
                # try to find approximate keywords
                if "happy" in mood_text:
                    values.append(0.75)
                elif "sad" in mood_text or "down" in mood_text:
                    values.append(-0.75)
                elif "calm" in mood_text or "okay" in mood_text or "neutral" in mood_text:
                    values.append(0.0)

    if not values:
        return 0.0
    try:
        return float(statistics.mean(values))
    except Exception as e:
        logger.exception("Error averaging mood scores: %s", e)
        return 0.0

def fetch_latest_assessment_score(user_id: str) -> float:
    """
    Get latest assessment score and normalize to [-1,1]. Assumes raw score is 0..100 (or similar).
    """
    try:
        assess_ref = db.collection("users").document(user_id).collection("assessments") \
            .order_by("time", direction=firestore.Query.DESCENDING) \
            .limit(1).stream()
    except Exception as e:
        logger.exception("Error reading assessments: %s", e)
        return 0.0

    for r in assess_ref:
        data = r.to_dict() or {}
        score = data.get("score") or data.get("assessment_score") or 0
        try:
            s = float(score)
            # normalize: assume 0..100 -> map to -1..1 where higher score = better
            if 0 <= s <= 100:
                norm = (s / 100.0) * 2.0 - 1.0  # 0->-1, 100->1
            else:
                # if already in -1..1
                norm = max(min(s, 1.0), -1.0)
            return float(norm)
        except Exception:
            continue
    return 0.0



def run_analysis_for_user(user_id: str, weights: dict = None) -> dict:
    """
    Main orchestration: fetch data, analyze and store suggestion.
    weights default: {'journal':0.5, 'mood':0.3, 'assessment':0.2}
    Returns a dict with results.
    """
    if weights is None:
        weights = {'journal': 0.5, 'mood': 0.3, 'assessment': 0.2}

    logger.info("Starting analysis for user: %s", user_id)

    journal_text = fetch_journal_text(user_id)
    mood_score = fetch_mood_history_score(user_id)
    assessment_score = fetch_latest_assessment_score(user_id)

    if not journal_text and abs(mood_score) < 1e-9 and abs(assessment_score) < 1e-9:
        logger.info("No data for user %s", user_id)
        return {"status": "no_data", "message": "No journal/mood/assessment data found."}

    sentiment_score = analyze_sentiment_text(journal_text) if journal_text else 0.0

    overall = (sentiment_score * weights['journal']) + (mood_score * weights['mood']) + (assessment_score * weights['assessment'])
    overall = float(round(overall, 3))

    advice = generate_advice_from_score(overall)

    
    suggestion_doc = {
        "time": datetime.datetime.utcnow(),
        "sentiment_score": float(sentiment_score),
        "mood_score": float(mood_score),
        "assessment_score": float(assessment_score),
        "overall_score": overall,
        "advice": advice,
        "source": "TextBlob+AggregatedModel"
    }

    try:
        db.collection("users").document(user_id).collection("suggestions").document("latest").set(suggestion_doc)
        logger.info("Saved suggestion for user %s", user_id)
    except Exception as e:
        logger.exception("Failed to save suggestion: %s", e)
        return {"status": "error", "message": f"Failed to save suggestion: {e}"}

    result = {"status": "success", **suggestion_doc}
    return result


if __name__ == "__main__":
    uid = input("Enter Firebase UID: ").strip()
    out = run_analysis_for_user(uid)
    print(out)
