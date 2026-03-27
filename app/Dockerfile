FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY main.py .

RUN mkdir -p /app/logs

ENV LOG_LEVEL=INFO
ENV PORT=5000
ENV WELCOME_TITLE="Welcome to the custom app"
ENV LOG_FILE=/app/logs/app.log

EXPOSE 5000

CMD ["python", "main.py"]
