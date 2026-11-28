FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY requirements-render.txt .
RUN pip install --no-cache-dir -r requirements-render.txt

COPY . .

EXPOSE 10000

# 1 worker + threads : tient dans les 512 Mo de l'offre gratuite de Render.
# timeout 60 s : Gemini + Tavily peuvent prendre ~20-30 s sur une question.
CMD gunicorn superapp_ia.wsgi:application --bind 0.0.0.0:${PORT:-10000} --workers 1 --threads 4 --timeout 60
