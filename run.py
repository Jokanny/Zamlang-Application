"""Start the development server: python run.py

Set HOST=0.0.0.0 to reach it from a phone on the same Wi-Fi.
"""

import os

from app import create_app

app = create_app()

if __name__ == "__main__":
    host = os.environ.get("HOST", "localhost")
    port = int(os.environ.get("PORT", "5000"))
    print(f"Zamlang Learn API running on http://{host}:{port}")
    app.run(host=host, port=port, debug=os.environ.get("FLASK_DEBUG") == "1")
