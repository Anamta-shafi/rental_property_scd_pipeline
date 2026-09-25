import os
from datetime import datetime, timedelta

from airflow.sdk import DAG
from airflow.providers.standard.operators.bash import BashOperator
from airflow.providers.standard.operators.python import PythonOperator


default_args = {
    "retries": 2,
    "retry_delay": timedelta(seconds=30),
}


def upload_snapshot_to_s3(**context):
    """Upload the CSV snapshot generate_snapshot just wrote to S3, using
    boto3 directly (no Airflow S3 connection/hook required).

    Reads the S3 bucket/prefix and AWS credentials from environment
    variables, and the file path from the XCom that generate_snapshot's
    BashOperator auto-pushed (its last stdout line).
    """
    import boto3

    file_path = context["ti"].xcom_pull(task_ids="generate_snapshot")
    if not file_path:
        raise ValueError(
            "No file path received from generate_snapshot via XCom -- "
            "check that the script's last stdout line is the file path."
        )
    if not os.path.isfile(file_path):
        raise FileNotFoundError(f"generate_snapshot reported {file_path}, but it does not exist")

    bucket_name = os.environ["S3_BUCKET_NAME"]
    key_prefix = os.environ.get("S3_KEY_PREFIX", "rental_property_snapshots")
    object_key = f"{key_prefix}/{os.path.basename(file_path)}"

    # boto3 picks up AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY / AWS_DEFAULT_REGION
    # (or AWS_SESSION_TOKEN, or an IAM role) from the environment automatically.
    s3 = boto3.client("s3")
    s3.upload_file(file_path, bucket_name, object_key)

    print(f"Uploaded {file_path} to s3://{bucket_name}/{object_key}")


with DAG(
    dag_id="rental_property_data_generator",

    start_date=datetime(2026, 9, 25),

    schedule="*/2 * * * *",

    catchup=False,

    max_active_runs=1,

    default_args=default_args,

    tags=[
        "rental-property",
        "synthetic-data",
        "scd-type-2",
    ],

    description=(
        "Generates one synthetic rental-property snapshot every 2 minutes "
        "and uploads it to S3 for the SCD Type 2 pipeline."
    ),
) as dag:

    generate_snapshot = BashOperator(
        task_id="generate_snapshot",

        bash_command=(
            "python /opt/airflow/project/simulator/generate_data.py "
            "--out /opt/airflow/project/data/generated "
            "--num-properties 250 "
            "--days 1"
        ),

        execution_timeout=timedelta(minutes=1, seconds=30),

        # Default is True, but made explicit: the script's last stdout line
        # (the file path) is what upload_to_s3 pulls via XCom below.
        do_xcom_push=True,
    )

    upload_to_s3 = PythonOperator(
        task_id="upload_to_s3",
        python_callable=upload_snapshot_to_s3,
        execution_timeout=timedelta(seconds=60),
    )

    generate_snapshot >> upload_to_s3