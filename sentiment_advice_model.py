import firebase_admin
from firebase_admin import credentials, firestore
from textblob import TextBlob
import datetime

# Initialize Firebase
cred = credentials.Certificate("firebase_key.json")  # your key file
firebase_admin.initialize_app(cred)
db = firestore.client()

def analyze_sentiment(text):
    """
    Analyze sentiment of given text using TextBlob.
    Returns a score between -1 (negative) and +1 (positive).
    """
    blob = TextBlob(text)
    return blob.sentiment.polarity

def generate_advice(sentiment_score):
    """
    Generate mental wellness advice based on sentiment score.
    """
    if sentiment_score > 0.3:
        return "You seem to be doing well! Keep focusing on gratitude and self-growth 🌱"
    elif sentiment_score > -0.2:
        return "You might be feeling a bit low. Try mindful breathing and journaling 💭"
    else:
        return "You seem quite down. Reach out to a loved one or take a calm walk 🌤️"

def run_analysis_for_user(user_id):
    """
    Collects journal entries and mood trends, performs sentiment analysis,
    stores updated advice in Firestore.
    """
    journal_ref = db.collection("users").document(user_id).collection("journal")
    entries = journal_ref.stream()

    all_text = ""
    for entry in entries:
        data = entry.to_dict()
        if "text" in data:
            all_text += data["text"] + " "

    if not all_text.strip():
        print("No journal data found for this user.")
        return

    sentiment_score = analyze_sentiment(all_text)
    advice_text = generate_advice(sentiment_score)

    # Save the analysis results
    db.collection("users").document(user_id).collection("suggestions").document("latest").set({
        "time": datetime.datetime.now(),
        "title": "AI Wellness Suggestion",
        "text": advice_text,
        "sentiment_score": sentiment_score
    })

    print(f"✅ Analysis done for {user_id}: {sentiment_score}, advice: {advice_text}")

# Example run — replace with your Firebase user UID:
# run_analysis_for_user("YOUR_FIREBASE_UID")
if __name__ == "__main__":
    print("✅ Sentiment model connected successfully to Firebase!")

    # Test sample text
    from textblob import TextBlob

    sample_text = "I feel very sad and anxious about my exams."
    blob = TextBlob(sample_text)
    sentiment = blob.sentiment.polarity

    print(f"Test Sentiment Score: {sentiment}")

    # Example advice output (this is just a test)
    if sentiment < -0.3:
        print("🧭 Advice: It's okay to feel this way. Try to relax, take deep breaths, and talk to someone you trust.")
    elif sentiment < 0.3:
        print("🧭 Advice: You seem neutral. Reflect on your thoughts — journaling can help bring clarity.")
    else:
        print("🧭 Advice: Great! Keep doing what makes you feel positive and balanced.")
