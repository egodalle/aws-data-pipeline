FROM python:3.11-slim

# Set working directory
WORKDIR /app

# Copy requirements and install dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy the script
COPY ec2_script.py .

# Set environment variables (override these at runtime)
ENV S3_BUCKET=""
ENV S3_PREFIX="raw/npi_dentists"

# Run the script
CMD ["python", "ec2_script.py"]

