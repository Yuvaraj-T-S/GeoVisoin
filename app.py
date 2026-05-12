"""
app.py — Flask backend for the InsightFace Facial Recognition System
====================================================================
This is the main server file. It handles:
  - Serving the HTML pages (enroll, verify, index)
  - Initialising the InsightFace model on startup
  - Providing REST API endpoints for enrollment and verification
  - Managing the SQLite database for persisting user data
"""

import os
import sqlite3
import json
import base64
import datetime
import numpy as np
import cv2
from flask import Flask, render_template, request, jsonify
from insightface.app import FaceAnalysis

# ─────────────────────────────────────────────
# 1. APP & DATABASE CONFIGURATION
# ─────────────────────────────────────────────

# Initialise Flask and tell it where templates/static files live
app = Flask(__name__)

# Path to our SQLite database file
DB_PATH = os.path.join(os.path.dirname(__file__), "database", "users.db")

def init_db():
    """
    Create the SQLite database and the 'users' table if they don't already exist.
    The embedding column stores the 512-float vector as a JSON string.
    """
    # Make sure the database folder exists
    os.makedirs(os.path.dirname(DB_PATH), exist_ok=True)

    # Open a connection and create the table schema
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            name        TEXT    NOT NULL,
            srn         TEXT    NOT NULL UNIQUE,
            embedding   TEXT    NOT NULL,   -- JSON array of 512 floats
            enrolled_at TEXT    NOT NULL    -- ISO-8601 timestamp
        )
    """)
    conn.commit()
    conn.close()


# ─────────────────────────────────────────────
# 2. INSIGHTFACE MODEL INITIALISATION
# ─────────────────────────────────────────────

def load_face_model():
    """
    Load the InsightFace 'buffalo_l' model pack.

    Providers list:
      - CUDAExecutionProvider  → uses the NVIDIA GPU for fast inference
      - CPUExecutionProvider   → automatic fallback if CUDA is unavailable

    ctx_id=0 selects the first GPU.
    det_size=(640, 640) is the input resolution for the face detector.
    """
    face_app = FaceAnalysis(
        name="buffalo_l",
        providers=["CUDAExecutionProvider", "CPUExecutionProvider"]
    )
    face_app.prepare(ctx_id=0, det_size=(640, 640))
    return face_app


# Load the model once when the server starts (expensive operation)
print("[INFO] Loading InsightFace model — this may take a few seconds...")
face_model = load_face_model()
print("[INFO] Model loaded successfully.")


# ─────────────────────────────────────────────
# 3. HELPER FUNCTIONS
# ─────────────────────────────────────────────

def decode_base64_image(b64_string: str) -> np.ndarray | None:
    """
    Convert a base64-encoded image (from the browser's canvas.toDataURL())
    into an OpenCV BGR numpy array.

    Returns None if decoding fails.
    """
    try:
        # Strip the data-URL prefix (e.g. "data:image/jpeg;base64,...")
        if "," in b64_string:
            b64_string = b64_string.split(",")[1]

        # Decode the base64 bytes to a numpy array, then to a BGR image
        img_bytes = base64.b64decode(b64_string)
        img_array = np.frombuffer(img_bytes, dtype=np.uint8)
        img = cv2.imdecode(img_array, cv2.IMREAD_COLOR)
        return img
    except Exception as e:
        print(f"[ERROR] Image decode failed: {e}")
        return None


def extract_embedding(img: np.ndarray) -> np.ndarray | None:
    """
    Run InsightFace on a BGR image and return the normalised face embedding.

    The embedding is a 512-dimensional L2-normalised vector (normed_embedding).
    Because it is already unit-length, cosine similarity equals the dot product.

    Returns None if no face is detected in the image.
    """
    faces = face_model.get(img)
    if not faces:
        return None
    # Use the largest detected face (by bounding-box area) for robustness
    largest = max(faces, key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1]))
    return largest.normed_embedding


def cosine_similarity(vec_a: np.ndarray, vec_b: np.ndarray) -> float:
    """
    Compute cosine similarity between two L2-normalised embedding vectors.
    Since both vectors are already unit-length, this reduces to a dot product.
    Score ranges from -1 (completely different) to 1 (identical).
    A score above MATCH_THRESHOLD is considered a match.
    """
    return float(np.dot(vec_a, vec_b))


# The minimum cosine similarity score to declare a successful match
MATCH_THRESHOLD = 0.40


# ─────────────────────────────────────────────
# 4. DATABASE ACCESS HELPERS
# ─────────────────────────────────────────────

def get_all_users() -> list[dict]:
    """
    Retrieve every enrolled user from SQLite.
    Converts the JSON-serialised embedding back to a numpy float32 array.
    """
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row      # enables column-name access
    cursor = conn.cursor()
    cursor.execute("SELECT id, name, srn, embedding, enrolled_at FROM users")
    rows = cursor.fetchall()
    conn.close()

    users = []
    for row in rows:
        users.append({
            "id":          row["id"],
            "name":        row["name"],
            "srn":         row["srn"],
            "embedding":   np.array(json.loads(row["embedding"]), dtype=np.float32),
            "enrolled_at": row["enrolled_at"]
        })
    return users


def save_user(name: str, srn: str, embedding: np.ndarray) -> bool:
    """
    Insert a new user record into SQLite.
    Returns True on success, False if the SRN already exists (UNIQUE constraint).
    """
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    try:
        cursor.execute(
            "INSERT INTO users (name, srn, embedding, enrolled_at) VALUES (?, ?, ?, ?)",
            (
                name,
                srn.upper(),
                json.dumps(embedding.tolist()),     # store as JSON string
                datetime.datetime.now().isoformat()
            )
        )
        conn.commit()
        return True
    except sqlite3.IntegrityError:
        # SRN already registered
        return False
    finally:
        conn.close()


def delete_user_by_srn(srn: str) -> bool:
    """
    Remove a user from the database by their SRN.
    Returns True if a row was deleted, False if the SRN was not found.
    """
    conn = sqlite3.connect(DB_PATH)
    cursor = conn.cursor()
    cursor.execute("DELETE FROM users WHERE srn = ?", (srn.upper(),))
    deleted = cursor.rowcount > 0
    conn.commit()
    conn.close()
    return deleted


# ─────────────────────────────────────────────
# 5. PAGE ROUTES (serve HTML templates)
# ─────────────────────────────────────────────

@app.route("/")
def index():
    """Render the landing/home page."""
    return render_template("index.html")


@app.route("/enroll")
def enroll_page():
    """Render the face enrollment page (Page 1)."""
    return render_template("enroll.html")


@app.route("/verify")
def verify_page():
    """Render the face verification page (Page 2)."""
    return render_template("verify.html")


# ─────────────────────────────────────────────
# 6. API ROUTES (JSON endpoints)
# ─────────────────────────────────────────────

@app.route("/api/enroll", methods=["POST"])
def api_enroll():
    """
    Enrollment endpoint.

    Expects a JSON body:
    {
        "name":   "John Doe",
        "srn":    "PES1UG22CS001",
        "frames": ["data:image/jpeg;base64,...", ...]   // 5 base64 images
    }

    Steps:
      1. Decode each base64 frame to an OpenCV image
      2. Extract a face embedding from each frame
      3. Average all valid embeddings → master embedding
      4. Re-normalise the averaged embedding to unit length
      5. Save (name, SRN, embedding) to SQLite

    Returns a success/error JSON response.
    """
    data = request.get_json()

    # Validate required fields
    name   = data.get("name", "").strip()
    srn    = data.get("srn",  "").strip()
    frames = data.get("frames", [])

    if not name or not srn:
        return jsonify({"success": False, "error": "Name and SRN are required."}), 400

    if len(frames) < 3:
        return jsonify({"success": False, "error": "At least 3 face frames are required."}), 400

    # Extract embeddings from each captured frame
    embeddings = []
    for i, frame_b64 in enumerate(frames):
        img = decode_base64_image(frame_b64)
        if img is None:
            continue
        emb = extract_embedding(img)
        if emb is not None:
            embeddings.append(emb)
        else:
            print(f"[WARN] No face detected in frame {i+1}")

    # Need at least 3 valid embeddings for a reliable registration
    if len(embeddings) < 3:
        return jsonify({
            "success": False,
            "error": f"Only {len(embeddings)} frame(s) had a detectable face. Please retake."
        }), 400

    # Average all embeddings and re-normalise back to unit length
    master_embedding = np.mean(np.stack(embeddings), axis=0)
    master_embedding /= np.linalg.norm(master_embedding)   # re-normalise

    # Persist to SQLite
    saved = save_user(name, srn, master_embedding)
    if not saved:
        return jsonify({"success": False, "error": f"SRN '{srn}' is already enrolled."}), 409

    return jsonify({
        "success": True,
        "message": f"{name} enrolled successfully with SRN {srn.upper()}.",
        "frames_used": len(embeddings)
    })


@app.route("/api/verify", methods=["POST"])
def api_verify():
    """
    Verification endpoint.

    Expects a JSON body:
    {
        "frame": "data:image/jpeg;base64,..."   // single base64 image
    }

    Steps:
      1. Decode the base64 frame
      2. Extract the face embedding from the frame
      3. Compare against every enrolled user's embedding via cosine similarity
      4. Return the best match if its score exceeds MATCH_THRESHOLD

    Returns:
    {
        "matched": true/false,
        "name":    "John Doe",       // only if matched
        "srn":     "PES1UG22CS001",  // only if matched
        "score":   0.73,             // cosine similarity of best match
        "error":   "..."             // only if something went wrong
    }
    """
    data = request.get_json()
    frame_b64 = data.get("frame", "")

    # Decode the incoming image
    img = decode_base64_image(frame_b64)
    if img is None:
        return jsonify({"matched": False, "error": "Invalid image data."}), 400

    # Extract face embedding from the live frame
    query_embedding = extract_embedding(img)
    if query_embedding is None:
        return jsonify({"matched": False, "error": "No face detected in frame."})

    # Load all enrolled users and compare
    users = get_all_users()
    if not users:
        return jsonify({"matched": False, "error": "No users enrolled yet."})

    # Find the user with the highest cosine similarity score
    best_score = -1.0
    best_user  = None
    for user in users:
        score = cosine_similarity(query_embedding, user["embedding"])
        if score > best_score:
            best_score = score
            best_user  = user

    # Check against the threshold
    if best_score >= MATCH_THRESHOLD:
        return jsonify({
            "matched": True,
            "name":    best_user["name"],
            "srn":     best_user["srn"],
            "score":   round(best_score, 4)
        })
    else:
        return jsonify({
            "matched": False,
            "score":   round(best_score, 4)
        })


@app.route("/api/users", methods=["GET"])
def api_list_users():
    """
    List all enrolled users (without embeddings, for the UI).
    Returns a JSON array of { id, name, srn, enrolled_at }.
    """
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    cursor = conn.cursor()
    cursor.execute("SELECT id, name, srn, enrolled_at FROM users ORDER BY enrolled_at DESC")
    rows = cursor.fetchall()
    conn.close()

    return jsonify([dict(row) for row in rows])


@app.route("/api/users/<srn>", methods=["DELETE"])
def api_delete_user(srn: str):
    """
    Delete a user from the database by their SRN.
    Returns 200 on success, 404 if the SRN was not found.
    """
    deleted = delete_user_by_srn(srn)
    if deleted:
        return jsonify({"success": True, "message": f"User {srn.upper()} removed."})
    else:
        return jsonify({"success": False, "error": f"SRN '{srn}' not found."}), 404


# ─────────────────────────────────────────────
# 7. ENTRY POINT
# ─────────────────────────────────────────────

if __name__ == "__main__":
    # Initialise the database schema before starting the server
    init_db()
    print("[INFO] Database initialised.")
    # Run in debug mode on localhost:5000
    # debug=False for production; threaded=False avoids CUDA context issues
    app.run(host="0.0.0.0", port=5000, debug=False, threaded=False)
