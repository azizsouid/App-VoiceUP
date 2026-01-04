# 🚀 How to Run STT_API

This guide will help you set up and run the STT_API transcription service.

## Prerequisites

- Python 3.8 or higher
- pip (Python package manager)

## Step 1: Navigate to STT_API Directory

```bash
cd VoiceUp-Application/STT_API
```

## Step 2: Create a Virtual Environment (Recommended)

### On Windows (PowerShell):
```powershell
python -m venv venv
.\venv\Scripts\Activate.ps1
```

### On Windows (Command Prompt):
```cmd
python -m venv venv
venv\Scripts\activate.bat
```

### On macOS/Linux:
```bash
python3 -m venv venv
source venv/bin/activate
```

## Step 3: Install Dependencies

```bash
pip install -r requirements.txt
```

**Note**: The first time you run this, it may take several minutes as it downloads:
- PyTorch (for Whisper backend)
- faster-whisper library
- The Whisper model (tiny model by default, ~75MB)

## Step 4: Run STT_API

```bash
python app.py
```

You should see output like:
```
INFO:stt_api:Loading Whisper model 'tiny' on device=cpu compute_type=None
 * Running on http://0.0.0.0:5001
 * Running on http://127.0.0.1:5001
```

## Step 5: Verify It's Running

Open a new terminal and test the health endpoint:

```bash
curl http://127.0.0.1:5001/health
```

Expected response:
```json
{"status": "ok", "model": "tiny", "device": "cpu"}
```

## Configuration (Optional)

You can configure the Whisper model and device using environment variables:

### Windows (PowerShell):
```powershell
$env:WHISPER_MODEL="small"    # Options: tiny, small, medium, large-v3
$env:WHISPER_DEVICE="cpu"     # Options: cpu, cuda (if you have GPU)
python app.py
```

### Windows (Command Prompt):
```cmd
set WHISPER_MODEL=small
set WHISPER_DEVICE=cpu
python app.py
```

### macOS/Linux:
```bash
export WHISPER_MODEL=small
export WHISPER_DEVICE=cpu
python app.py
```

**Model Options:**
- `tiny` - Fastest, least accurate (~75MB)
- `small` - Good balance (~500MB)
- `medium` - Better accuracy (~1.5GB)
- `large-v3` - Best accuracy (~3GB)

## Testing

You can test the transcription service with the provided test client:

```bash
python client_post.py path/to/audio/file.wav
```

## Important Notes

1. **Port**: STT_API runs on port **5001** (the main backend runs on port 5000)
2. **First Run**: The first time you run it, it will download the Whisper model, which may take a few minutes
3. **Keep Running**: Keep this terminal open while using the VoiceUp app - the service needs to be running for voice message transcriptions to work
4. **Performance**: The `tiny` model is fast but less accurate. For better results, use `small` or `medium`

## Troubleshooting

### Error: "No module named 'faster_whisper'"
- Make sure you've activated your virtual environment
- Run `pip install -r requirements.txt` again

### Error: "Port 5001 is already in use"
- Another instance of STT_API might be running
- Check running processes and stop any existing STT_API instances
- Or change the port in `app.py` (but then update frontend config too)

### Slow Transcription
- The `tiny` model is faster but less accurate
- Consider using `small` for better balance
- If you have a GPU, set `WHISPER_DEVICE=cuda` for much faster processing

### Out of Memory
- Use a smaller model (e.g., `tiny` instead of `medium`)
- Make sure you have enough RAM (recommended: 4GB+ for tiny, 8GB+ for small)

