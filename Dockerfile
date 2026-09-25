FROM apache/airflow:3.3.2

COPY requirements.txt /requirements.txt
RUN pip install --no-cache-dir -r /requirements.txt

COPY simulator/generate_data_requirements.txt /generate_data_requirements.txt
RUN pip install --no-cache-dir -r /generate_data_requirements.txt