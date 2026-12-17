FROM python:3.12-slim

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY compartido ./compartido
COPY servicios/__init__.py ./servicios/__init__.py
COPY servicios/reportes_chat_ia ./servicios/reportes_chat_ia

EXPOSE 8004
CMD ["uvicorn", "servicios.reportes_chat_ia.main:app", "--host", "0.0.0.0", "--port", "8004"]
