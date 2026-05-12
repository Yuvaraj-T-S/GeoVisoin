# Implementing a Facial Recognition System with InsightFace
### A Step-by-Step Technical Guide

---

> **Audience:** Computer science students and developers who want to understand and build a facial recognition web application **from scratch, without using AI-assisted code generation.**  
> **Goal:** By the end of this guide you will understand every component of the system, why each decision was made, and how to implement it yourself.

---

## Table of Contents

1. [What is Facial Recognition?](#1-what-is-facial-recognition)
2. [How InsightFace Works — The Science](#2-how-insightface-works--the-science)
3. [The ArcFace Model Explained](#3-the-arcface-model-explained)
4. [Face Embeddings — What Are They?](#4-face-embeddings--what-are-they)
5. [Cosine Similarity — The Math Behind Matching](#5-cosine-similarity--the-math-behind-matching)
6. [System Architecture Overview](#6-system-architecture-overview)
7. [Setting Up Your Python Environment](#7-setting-up-your-python-environment)
8. [Installing Dependencies](#8-installing-dependencies)
9. [Loading the InsightFace Model in Python](#9-loading-the-insightface-model-in-python)
10. [Extracting a Face Embedding](#10-extracting-a-face-embedding)
11. [Building the Enrollment Pipeline](#11-building-the-enrollment-pipeline)
12. [Storing Embeddings in SQLite](#12-storing-embeddings-in-sqlite)
13. [Building the Verification Pipeline](#13-building-the-verification-pipeline)
14. [Connecting the Backend to a Web Frontend (Flask)](#14-connecting-the-backend-to-a-web-frontend-flask)
15. [Accessing the Webcam in a Browser](#15-accessing-the-webcam-in-a-browser)
16. [Sending Frames from the Browser to the Server](#16-sending-frames-from-the-browser-to-the-server)
17. [Security Considerations](#17-security-considerations)
18. [Common Pitfalls and How to Fix Them](#18-common-pitfalls-and-how-to-fix-them)
19. [Tuning the Match Threshold](#19-tuning-the-match-threshold)
20. [What to Build Next](#20-what-to-build-next)

---

## 1. What is Facial Recognition?

Facial recognition is a **biometric identification technology** that compares a captured image of a person's face against stored records to establish identity.

It consists of two distinct tasks:

| Task | Description | Also called |
|------|-------------|-------------|
| **Detection** | Find where faces are in an image (bounding boxes) | Face localisation |
| **Recognition** | Identify *who* the face belongs to | Face identification / verification |

This system performs **1:N verification** — comparing one live face against N enrolled faces.

```
┌──────────────┐       ┌──────────────────┐       ┌──────────────────┐
│  Live Webcam │──────▶│  Face Detection  │──────▶│ Feature Extraction│
│   Frame      │       │  (Find the face) │       │ (512-D Embedding) │
└──────────────┘       └──────────────────┘       └────────┬─────────┘
                                                            │
                                                   Cosine Similarity
                                                            │
                                                   ┌────────▼─────────┐
                                                   │  SQLite Database  │
                                                   │  (Stored faces)   │
                                                   └──────────────────┘
```

---

## 2. How InsightFace Works — The Science

[InsightFace](https://github.com/deepinsight/insightface) is an open-source library providing state-of-the-art 2D and 3D face analysis algorithms.

The **`buffalo_l`** model pack (the one used in this project) bundles three deep neural networks:

| Network | Role | Input | Output |
|---------|------|-------|--------|
| **RetinaFace** (SCRFD) | Face detector — finds bounding boxes and 5 facial landmarks | Full image | `[x1,y1,x2,y2]` per face + confidence |
| **2D106Det** | Face alignment — fits 106 facial landmarks for precise geometry | Cropped face | 106 `(x,y)` points |
| **ArcFace (R100)** | Feature extractor — the core recognition model | 112×112 aligned face crop | 512-float embedding vector |

### Step-by-step data flow through the model

```
Raw Image (BGR)
      │
      ▼
┌─────────────┐
│  SCRFD      │  ◀── RetinaFace variant, much faster than original RetinaFace
│  Detector   │      Outputs: bbox [x1,y1,x2,y2], 5 keypoints, detection score
└──────┬──────┘
       │ Crop + align face to 112×112 using 5 keypoints
       ▼
┌─────────────┐
│  2D106Det   │  ◀── Optional; used for accurate landmark alignment
│  Aligner    │      Outputs: 106 precise facial landmarks
└──────┬──────┘
       │ Normalised 112×112 face image
       ▼
┌─────────────┐
│  ArcFace    │  ◀── ResNet100 backbone trained with ArcFace loss
│  R100       │      Outputs: 512-float L2-normalised embedding
└─────────────┘
```

---

## 3. The ArcFace Model Explained

ArcFace is a **discriminative face recognition model** trained with a special loss function called **Additive Angular Margin Loss**.

### Why not just use a regular classifier?

A standard classifier outputs a probability for each known class (person). If you train on 100 people and then add person 101, you must retrain the entire model. This doesn't scale.

### The Embedding Approach

Instead, ArcFace trains the network to map each face to a point on a **high-dimensional hypersphere**. The key property:

> Faces of the **same person** cluster tightly together on the sphere.  
> Faces of **different people** are pushed far apart.

The **angular margin** in ArcFace forces an additional angular gap between classes, making the embeddings far more discriminative than previous softmax-based methods.

```
         Person A ●──●  ← Same person: small angular gap
                    \
                     \  ← Angular margin enforces separation
                      \
         Person B ●──● ← Different person: large angular gap
```

This means you can recognise **any person** — including ones never seen during training — by simply measuring the angle between their embedding and stored embeddings.

---

## 4. Face Embeddings — What Are They?

A **face embedding** is a dense numerical vector that encodes the geometric and textural properties of a face.

- The ArcFace model produces a **512-dimensional** vector.
- Each dimension captures a different abstract facial feature (jaw width, eye spacing, nose shape, etc. — but not explicitly labelled).
- The vector is **L2-normalised** (its length is exactly 1.0).

### Example (simplified to 4D for illustration)

```python
# Real embeddings are 512-D — this is illustrative only
alice_embedding = [0.72, -0.31, 0.58, 0.22]  # Alice
alice_again     = [0.71, -0.33, 0.57, 0.24]  # Alice again (very similar)
bob_embedding   = [-0.45, 0.82, -0.29, 0.11] # Bob (completely different)
```

### Why L2-normalise?

Normalising to unit length means we can use the **dot product** instead of the full cosine formula. This makes similarity computation extremely fast (a single matrix multiplication against all stored vectors).

---

## 5. Cosine Similarity — The Math Behind Matching

Cosine similarity measures the **angle** between two vectors, not their magnitude.

### Formula

$$\text{similarity}(A, B) = \frac{A \cdot B}{|A| \cdot |B|}$$

Since ArcFace embeddings are already unit-length (L2-normalised), the norms are both 1:

$$\text{similarity}(A, B) = A \cdot B \quad \text{(just the dot product!)}$$

### Score interpretation

| Score range | Meaning |
|-------------|---------|
| `0.85 – 1.0` | Near-certain match (same person, same lighting) |
| `0.50 – 0.85` | Likely match |
| `0.40 – 0.50` | Possible match — near the decision boundary |
| `< 0.40` | Different person |
| `< 0.0` | Very different (rare with real faces) |

### Choosing a threshold

The threshold balances two types of error:

- **False Accept Rate (FAR)** — wrongly granting access to an imposter (lower threshold → higher FAR)
- **False Reject Rate (FRR)** — wrongly denying access to a genuine user (higher threshold → higher FRR)

For a demo system, `threshold = 0.40` is a safe starting point with `buffalo_l`.

---

## 6. System Architecture Overview

```
Browser (HTML + JS)
       │
       │  POST /api/enroll   { name, srn, frames: [base64, ...] }
       │  POST /api/verify   { frame: base64 }
       │
       ▼
Flask Web Server (Python)  ─────────────────────────────────┐
       │                                                     │
       │  insightface.FaceAnalysis                          SQLite DB
       │    ├── SCRFD detector                              users table
       │    └── ArcFace R100 extractor                     (name, srn, embedding)
       │
       │  onnxruntime (CUDA / CPU)
       │
       ▼
NVIDIA GPU (CUDA) / CPU fallback
```

**Data flow for enrollment:**
1. Browser captures 5 frames (different angles) from the webcam.
2. Each frame is JPEG-compressed and base64-encoded.
3. All 5 frames + name + SRN are POSTed to `/api/enroll`.
4. Flask decodes each frame, runs InsightFace, gets 5 embeddings.
5. Embeddings are averaged and re-normalised → master embedding.
6. `(name, srn, master_embedding)` is stored in SQLite.

**Data flow for verification:**
1. Browser sends one frame every 1.5 seconds to `/api/verify`.
2. Flask decodes the frame and extracts an embedding.
3. The embedding is compared against every row in SQLite via dot product.
4. The best match is returned if its score ≥ threshold.

---

## 7. Setting Up Your Python Environment

Always use a virtual environment to isolate project dependencies.

```bash
# Step 1: Create a virtual environment named 'venv'
python -m venv venv

# Step 2: Activate it
# Windows:
venv\Scripts\activate
# macOS / Linux:
source venv/bin/activate

# Step 3: Verify you are using the right Python
python --version   # Should show 3.10 or 3.11
```

> **Why a virtual environment?**  
> InsightFace, ONNX Runtime, and OpenCV have many dependencies. A venv prevents conflicts with other projects on your machine.

---

## 8. Installing Dependencies

### Core dependencies

```bash
pip install flask>=3.0.0
pip install insightface>=0.7.3
pip install opencv-python>=4.9.0
pip install numpy>=1.24.0
pip install Pillow>=10.0.0
```

### ONNX Runtime — CPU or GPU?

InsightFace uses ONNX Runtime to run its neural network models.

**CPU only (simpler setup):**
```bash
pip install onnxruntime>=1.17.0
```

**NVIDIA GPU (faster — requires CUDA 11.x or 12.x):**
```bash
pip install onnxruntime-gpu>=1.17.0
```

> **Important:** `onnxruntime-gpu` and `onnxruntime` conflict. Install only one.  
> You must also have the correct CUDA and cuDNN versions installed system-wide.

### Verifying GPU availability

```python
import onnxruntime as ort
print(ort.get_available_providers())
# Should include: ['CUDAExecutionProvider', 'CPUExecutionProvider']
```

---

## 9. Loading the InsightFace Model in Python

```python
from insightface.app import FaceAnalysis

# Create the FaceAnalysis object
# name='buffalo_l' selects the large model pack (best accuracy)
# providers list: try CUDA first, fall back to CPU
app = FaceAnalysis(
    name='buffalo_l',
    providers=['CUDAExecutionProvider', 'CPUExecutionProvider']
)

# Prepare the model
# ctx_id=0  → use the first GPU (ignored for CPU provider)
# det_size  → the resolution fed to the face detector
#             Larger = more accurate but slower
app.prepare(ctx_id=0, det_size=(640, 640))
```

> **Why call `prepare()` separately?**  
> `prepare()` downloads the model weights (on first run), loads them into GPU/CPU memory, and warms up the inference engine. This takes 3–10 seconds, so you do it **once at startup**, not on every request.

---

## 10. Extracting a Face Embedding

```python
import cv2
import numpy as np

def get_embedding(image_path: str) -> np.ndarray | None:
    """
    Load an image from disk and extract the ArcFace embedding.

    Returns a 512-element L2-normalised numpy array,
    or None if no face was detected.
    """
    # Load image in BGR format (OpenCV default)
    img = cv2.imread(image_path)
    if img is None:
        raise FileNotFoundError(f"Image not found: {image_path}")

    # Run the full InsightFace pipeline
    # Returns a list of Face objects, one per detected face
    faces = app.get(img)

    if not faces:
        return None   # No face in this image

    # If multiple faces detected, pick the largest (closest to camera)
    largest_face = max(
        faces,
        key=lambda f: (f.bbox[2] - f.bbox[0]) * (f.bbox[3] - f.bbox[1])
    )

    # normed_embedding is the ArcFace 512-D unit vector
    return largest_face.normed_embedding
```

### What does a `Face` object contain?

| Property | Type | Description |
|----------|------|-------------|
| `face.bbox` | `[x1, y1, x2, y2]` | Bounding box in pixel coordinates |
| `face.det_score` | `float` | Detection confidence (0–1) |
| `face.kps` | `5×2 array` | 5 facial keypoints (eyes, nose, mouth) |
| `face.landmark_2d_106` | `106×2 array` | 106 alignment landmarks |
| `face.embedding` | `512-float array` | Raw (un-normalised) embedding |
| `face.normed_embedding` | `512-float array` | L2-normalised embedding ← **use this** |

---

## 11. Building the Enrollment Pipeline

Enrollment is the process of **registering a new user** by storing their face embedding.

### Why capture multiple angles?

A single frontal photo may not match well when the person turns their head or sits in different lighting. Averaging embeddings from multiple viewpoints creates a more **robust representation**.

```python
import numpy as np

def enroll_user(name: str, srn: str, image_paths: list[str]) -> np.ndarray:
    """
    Create a master embedding for a user from multiple images.

    Steps:
      1. Extract an embedding from each image
      2. Stack all valid embeddings into a matrix
      3. Compute the average (mean) embedding
      4. Re-normalise back to unit length (averaging breaks unit length)
    """
    embeddings = []

    for path in image_paths:
        emb = get_embedding(path)
        if emb is not None:
            embeddings.append(emb)
        else:
            print(f"Warning: no face found in {path}")

    if len(embeddings) < 3:
        raise ValueError("Need at least 3 valid face images for enrollment.")

    # Stack into shape (N, 512), then average along axis 0 → (512,)
    stacked = np.stack(embeddings, axis=0)
    mean_emb = np.mean(stacked, axis=0)

    # Re-normalise: averaging disrupts the unit-length property
    mean_emb /= np.linalg.norm(mean_emb)

    return mean_emb  # Ready to store
```

---

## 12. Storing Embeddings in SQLite

Python ships with `sqlite3` in the standard library — no extra install needed.

```python
import sqlite3
import json
import datetime

DB_PATH = "database/users.db"

def init_database():
    """Create the users table if it doesn't exist."""
    conn = sqlite3.connect(DB_PATH)
    conn.execute("""
        CREATE TABLE IF NOT EXISTS users (
            id          INTEGER PRIMARY KEY AUTOINCREMENT,
            name        TEXT    NOT NULL,
            srn         TEXT    NOT NULL UNIQUE,
            embedding   TEXT    NOT NULL,
            enrolled_at TEXT    NOT NULL
        )
    """)
    conn.commit()
    conn.close()

def save_embedding(name: str, srn: str, embedding: np.ndarray):
    """
    Insert a new user into the database.

    The embedding (numpy array) is serialised to a JSON string
    because SQLite has no native array type.
    """
    conn = sqlite3.connect(DB_PATH)
    try:
        conn.execute(
            "INSERT INTO users (name, srn, embedding, enrolled_at) VALUES (?, ?, ?, ?)",
            (name, srn, json.dumps(embedding.tolist()), datetime.datetime.now().isoformat())
        )
        conn.commit()
    except sqlite3.IntegrityError:
        raise ValueError(f"SRN '{srn}' is already enrolled.")
    finally:
        conn.close()

def load_all_embeddings() -> list[dict]:
    """
    Load all user records from the database.
    Deserialises the JSON embedding string back to a numpy array.
    """
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    rows = conn.execute("SELECT name, srn, embedding FROM users").fetchall()
    conn.close()

    return [
        {
            "name":      row["name"],
            "srn":       row["srn"],
            "embedding": np.array(json.loads(row["embedding"]), dtype=np.float32)
        }
        for row in rows
    ]
```

---

## 13. Building the Verification Pipeline

```python
def verify_face(query_image_path: str, threshold: float = 0.40) -> dict:
    """
    Compare a query image against all enrolled users.

    Returns a dict:
      { matched: bool, name: str|None, srn: str|None, score: float }
    """
    # Step 1: Extract embedding from the query image
    query_emb = get_embedding(query_image_path)
    if query_emb is None:
        return {"matched": False, "error": "No face detected"}

    # Step 2: Load all enrolled users
    users = load_all_embeddings()
    if not users:
        return {"matched": False, "error": "No users enrolled"}

    # Step 3: Compute cosine similarity against each enrolled embedding
    best_score = -1.0
    best_user  = None

    for user in users:
        # Dot product of two L2-normalised vectors = cosine similarity
        score = float(np.dot(query_emb, user["embedding"]))
        if score > best_score:
            best_score = score
            best_user  = user

    # Step 4: Threshold decision
    if best_score >= threshold:
        return {
            "matched": True,
            "name":    best_user["name"],
            "srn":     best_user["srn"],
            "score":   round(best_score, 4)
        }
    else:
        return {"matched": False, "score": round(best_score, 4)}
```

### Scalability note

For databases with thousands of users, looping through each embedding is slow. Use **FAISS** (Facebook AI Similarity Search) for O(log N) nearest-neighbour lookup:

```python
import faiss

# Build an index from stored embeddings
embeddings_matrix = np.stack([u["embedding"] for u in users])
index = faiss.IndexFlatIP(512)  # Inner Product = cosine similarity for L2-normed vectors
index.add(embeddings_matrix)

# Query
D, I = index.search(query_emb.reshape(1, -1), k=1)
# D[0][0] = best similarity score, I[0][0] = index of best match
```

---

## 14. Connecting the Backend to a Web Frontend (Flask)

Flask is a lightweight Python web framework that turns your Python functions into HTTP endpoints.

```python
from flask import Flask, request, jsonify, render_template
import base64, numpy as np, cv2

app = Flask(__name__)

@app.route("/")
def index():
    # Flask looks for templates/index.html
    return render_template("index.html")

@app.route("/api/enroll", methods=["POST"])
def api_enroll():
    """
    Receive enrollment data from the browser and save the user.
    Expected JSON: { name, srn, frames: [base64_jpg, ...] }
    """
    data   = request.get_json()
    name   = data["name"]
    srn    = data["srn"]
    frames = data["frames"]  # list of base64 strings

    embeddings = []
    for b64 in frames:
        # Decode base64 → numpy image
        img_bytes = base64.b64decode(b64.split(",")[1])
        img_array = np.frombuffer(img_bytes, dtype=np.uint8)
        img = cv2.imdecode(img_array, cv2.IMREAD_COLOR)

        emb = get_embedding_from_array(img)  # same logic as before
        if emb is not None:
            embeddings.append(emb)

    master_emb = np.mean(np.stack(embeddings), axis=0)
    master_emb /= np.linalg.norm(master_emb)
    save_embedding(name, srn, master_emb)

    return jsonify({"success": True})

if __name__ == "__main__":
    init_database()
    app.run(port=5000, threaded=False)  # threaded=False avoids CUDA context issues
```

---

## 15. Accessing the Webcam in a Browser

The browser's `MediaDevices` API provides secure access to the user's camera.

```javascript
async function startWebcam() {
  // Request camera access — browser will prompt the user for permission
  const stream = await navigator.mediaDevices.getUserMedia({
    video: {
      width:  { ideal: 1280 },
      height: { ideal: 720  },
      facingMode: "user"     // front-facing camera on mobile
    }
  });

  // Attach the stream to a <video> element
  const video = document.getElementById("video");
  video.srcObject = stream;

  // Wait until the video has loaded metadata (know its dimensions)
  video.addEventListener("loadedmetadata", () => {
    console.log(`Camera ready: ${video.videoWidth} × ${video.videoHeight}`);
  });
}
```

### Why use `autoplay`, `playsinline`, and `muted` on the `<video>` tag?

| Attribute | Reason |
|-----------|--------|
| `autoplay` | Starts playing as soon as the stream is attached |
| `playsinline` | Prevents iOS Safari from going fullscreen |
| `muted` | Required for autoplay to work without user gesture in most browsers |

---

## 16. Sending Frames from the Browser to the Server

```javascript
/**
 * Capture a single frame from the video and send it to the server.
 */
async function sendFrameForVerification() {
  // 1. Create a hidden canvas matching the video's resolution
  const canvas = document.createElement("canvas");
  canvas.width  = video.videoWidth;
  canvas.height = video.videoHeight;

  // 2. Draw the current video frame onto the canvas
  const ctx = canvas.getContext("2d");
  ctx.drawImage(video, 0, 0);

  // 3. Export as a base64-encoded JPEG data-URL
  //    The second argument (0.85) controls JPEG quality (0–1)
  const base64Frame = canvas.toDataURL("image/jpeg", 0.85);

  // 4. POST the base64 string to the Flask endpoint
  const response = await fetch("/api/verify", {
    method:  "POST",
    headers: { "Content-Type": "application/json" },
    body:    JSON.stringify({ frame: base64Frame })
  });

  // 5. Parse and use the server's response
  const result = await response.json();
  if (result.matched) {
    console.log(`Matched: ${result.name} (score: ${result.score})`);
  } else {
    console.log("No match found.");
  }
}

// Run verification every 1.5 seconds
setInterval(sendFrameForVerification, 1500);
```

---

## 17. Security Considerations

> **This demo system is not production-ready.** Consider these mitigations before deploying:

### 1. Liveness Detection (Anti-Spoofing)
A photo of someone's face can fool a face recognition system. Add a **liveness detector** to verify the face is from a real, live person (e.g., blink detection, 3D depth analysis).

InsightFace includes basic anti-spoofing models. Production systems use dedicated models.

### 2. HTTPS Only
The `getUserMedia` webcam API **only works on HTTPS** (or localhost). Never deploy over plain HTTP.

### 3. Protecting Embeddings
Embeddings are biometric data. In production:
- Encrypt the database at rest.
- Never expose embeddings via the API.
- Follow GDPR / biometric data regulations in your jurisdiction.

### 4. Rate Limiting
The `/api/verify` endpoint is called every 1.5 seconds. Add server-side rate limiting (e.g., with `flask-limiter`) to prevent abuse.

### 5. Input Validation
Always sanitise inputs on the server. Validate that frames are valid images before passing them to the model.

---

## 18. Common Pitfalls and How to Fix Them

| Problem | Cause | Fix |
|---------|-------|-----|
| `No face detected` even though face is visible | Poor lighting or face too small | Improve lighting; sit closer to camera |
| Model loads but CUDA provider not used | `onnxruntime` (CPU) installed instead of `onnxruntime-gpu` | `pip uninstall onnxruntime && pip install onnxruntime-gpu` |
| App crashes with CUDA context error | `threaded=True` in Flask causes multiple threads sharing one GPU context | Use `app.run(threaded=False)` |
| SRN "already enrolled" error | UNIQUE constraint triggered | Delete the old record first via DELETE endpoint |
| Slow enrollment (>5s per frame) | Model loading in every request | Load the model **once** at startup, store as a global |
| Webcam not accessible | Running on HTTP (non-localhost) | Use HTTPS or test only on `localhost` |
| Low match scores for same person | Enrolled under very different lighting | Re-enroll under similar conditions to where verification happens |

---

## 19. Tuning the Match Threshold

The threshold is not fixed — it depends on your use case:

```
                FAR ↓                              FRR ↓
  (fewer impostors accepted)              (fewer genuine users rejected)
        ─────────────────────────────────────────────────────
                 0.30        0.40        0.50        0.60
                             ↑
                        Recommended start
                        for buffalo_l
```

### How to measure accuracy and choose a threshold:

1. Collect a test set of same-person pairs (genuine) and different-person pairs (impostor).
2. Compute cosine similarity scores for all pairs.
3. Plot the score distributions.
4. Choose the threshold where `FAR = FRR` (Equal Error Rate — EER).

For `buffalo_l` on typical indoor webcam conditions, the EER threshold is typically **0.38 – 0.45**.

---

## 20. What to Build Next

Once the basic system works, here are meaningful extensions:

| Feature | Difficulty | Description |
|---------|------------|-------------|
| **Liveness detection** | Medium | Add InsightFace's `antispoof` model to reject printed photos |
| **Access log** | Easy | Log every verification attempt (timestamp, result, score) to SQLite |
| **Admin dashboard** | Medium | Visualise enrolled users, access logs, and system health |
| **FAISS indexing** | Medium | Replace linear scan with FAISS for fast lookup over thousands of users |
| **Multi-camera support** | Hard | Run multiple camera feeds simultaneously |
| **REST API auth** | Easy | Add API key or JWT authentication to all endpoints |
| **Face quality check** | Medium | Reject blurry, dark, or partially occluded faces before enrollment |
| **Continuous learning** | Hard | Update stored embeddings on each successful verification |

---

## Appendix: Full Dependency List

```
flask>=3.0.0
insightface>=0.7.3
onnxruntime-gpu>=1.17.0   # or onnxruntime for CPU-only
opencv-python>=4.9.0
numpy>=1.24.0
Pillow>=10.0.0
```

**System requirements for GPU acceleration:**
- NVIDIA GPU (GTX 1060 or better recommended)
- CUDA Toolkit 11.x or 12.x
- cuDNN matching your CUDA version
- Driver version ≥ 450.x

---

*Created as a technical tutorial for the InsightFace Facial Recognition System project.*  
*All code examples are illustrative — refer to `app.py` for the full production-ready implementation.*
