// functions/index.js
// FREE TIER AI LOGIC: Using 1st Generation (v1) syntax to deploy on the Spark plan.

// Use v1 syntax, compatible with the Spark plan and nodejs18 engine setting.
const functions = require('firebase-functions/v1'); 
const admin = require('firebase-admin');
const sentiment = require('sentiment'); 

// Initialize Firebase Admin SDK
admin.initializeApp();
const db = admin.firestore();

/**
 * Cloud Function triggered when a new Mood History entry is created.
 * It calculates the risk index and updates the dashboard suggestion.
 */
exports.analyzeSentimentAndSuggest = functions.firestore
    .document('users/{userId}/mood_history/{docId}')
    .onCreate(async (snap, context) => { // Using onCreate for v1 trigger syntax

    const userId = context.params.userId;
    const data = snap.data();
    
    const moodNote = data.mood_note || "";
    const moodValue = data.mood_value; // Scale: 0 (Very Sad) to 4 (Very Happy)
    
    // --- 1. Sentiment Analysis ---
    const sentimentResult = sentiment(moodNote);
    const polarityScore = sentimentResult.score; // Score from -5 (negative) to +5 (positive)

    // --- 2. Fetch Assessment Score ---
    // We rely on the base user document to quickly get the initial assessment risk.
    const userDoc = await db.collection('users').doc(userId).get();
    const assessmentScore = userDoc.data()?.lastAssessmentScore || 5;
    
    // --- 3. Composite Risk Calculation (Trend is EXCLUDED for free tier) ---
    
    // Normalize Assessment Risk (Max Score = 20): Range 0 (low risk) to 1 (max risk)
    const normalizedAssessment = Math.min(assessmentScore / 20.0, 1.0); 

    // Normalized Mood Risk: 0 (Happy=low risk) to 1 (Sad=high risk)
    const normalizedMoodRisk = (4 - moodValue) / 4.0;
    
    // Normalized Sentiment Risk: 0 (Positive=low risk) to 1 (Negative=high risk)
    // We cap the normalization at 1.0 to prevent hyper-positive/negative scores from skewing risk too much.
    const normalizedSentimentRisk = Math.min(1.0 - (polarityScore / 5.0), 1.0); 

    // Weights: W_ASSESSMENT (0.5), W_MOOD (0.25), W_SENTIMENT (0.25)
    // Note: Weights sum to 1.0. Index range: 0 to 1.5 (theoretical max)
    const W_ASSESSMENT = 0.5; 
    const W_MOOD = 0.25;
    const W_SENTIMENT = 0.25;
    
    const riskIndex = (W_ASSESSMENT * normalizedAssessment) + 
                      (W_MOOD * normalizedMoodRisk) + 
                      (W_SENTIMENT * normalizedSentimentRisk);

    // --- 4. Generate Tiered Solution ---
    let solutionTitle, solutionText, solutionTier;

    if (riskIndex > 1.0) { // High Risk Threshold
        solutionTier = "CRITICAL";
        solutionTitle = "High Support Recommended 🚨";
        solutionText = `Your combined risk factors are high (Index: ${riskIndex.toFixed(2)}). Focus on grounding exercises and prioritize reaching out to a professional or trusted contact immediately.`;
    } else if (riskIndex > 0.6) { // Caution Threshold
        solutionTier = "CAUTION";
        solutionTitle = "Focus on Balance 🌿";
        solutionText = `Scores suggest rising stress (Index: ${riskIndex.toFixed(2)}). Increase mindful breathing and ensure consistency in your sleep routine. Review your habits tab.`;
    } else { // Low Risk/Maintenance
        solutionTier = "MAINTENANCE";
        solutionTitle = "Green Zone: Consistent Stability 🧘";
        solutionText = `You are showing consistent stability (Index: ${riskIndex.toFixed(2)})! Keep maintaining your daily habits and explore new positive journaling prompts.`;
    }

    // --- 5. Save to Dashboard Stream ---
    await db.collection("users").doc(userId).collection("suggestions").doc("latest").set({
        time: admin.firestore.FieldValue.serverTimestamp(),
        title: solutionTitle,
        text: solutionText,
        tier: solutionTier,
        composite_risk: riskIndex,
    });

    return null;
});