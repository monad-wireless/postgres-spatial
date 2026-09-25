"""Exercise fresh and existing PG18 volumes. Only disposable local resources.

Requires Python 3.10+ and Docker. Publishes no port; every container uses
--network none. Cleanup names only the containers/volumes made by this run.
"""

from __future__ import annotations

import argparse
from contextlib import contextmanager
from pathlib import Path
import re
import subprocess
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]


def docker(*args: str, input_text: str | None = None) -> str:
    return subprocess.run(
        ["docker", *args], input=input_text, text=True, check=True,
        stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=180,
    ).stdout.strip()


@contextmanager
def volume():
    name = "postgres-spatial-test-" + uuid.uuid4().hex
    docker("volume", "create", "--label", "postgres-spatial.test=true", name)
    try:
        yield name
    finally:
        docker("volume", "rm", name)


@contextmanager
def server(image: str, data: str):
    name = "postgres-spatial-test-" + uuid.uuid4().hex
    docker(
        "run", "--detach", "--name", name, "--platform", "linux/amd64",
        "--network", "none", "--label", "postgres-spatial.test=true",
        "--env", "POSTGRES_PASSWORD=disposable-local-test-only",
        "--env", "POSTGRES_DB=spatial_test",
        "--volume", data + ":/var/lib/postgresql", image,
    )
    try:
        deadline = time.monotonic() + 120
        while time.monotonic() < deadline:
            try:
                # The initdb temporary server only listens on the Unix socket.
                docker("exec", name, "pg_isready", "-h", "127.0.0.1", "-U", "postgres", "-d", "spatial_test")
                break
            except subprocess.CalledProcessError:
                if docker("inspect", "--format", "{{.State.Running}}", name) != "true":
                    raise RuntimeError("Postgres exited during startup")
                time.sleep(0.5)
        else:
            raise TimeoutError("Postgres did not become ready")
        yield name
    except BaseException:
        subprocess.run(["docker", "logs", name], check=False, timeout=30)
        raise
    finally:
        docker("stop", "--time", "30", name)
        docker("rm", name)


def sql(name: str, statement: str) -> str:
    return docker("exec", "-i", name, "psql", "-X", "-v", "ON_ERROR_STOP=1",
                  "-U", "postgres", "-d", "spatial_test", "-At", input_text=statement)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--image", default="postgres-spatial:test")
    args = parser.parse_args()
    match = re.search(r"^ARG BASE_IMAGE=(.+)$", (ROOT / "Dockerfile").read_text(), re.MULTILINE)
    if match is None:
        raise RuntimeError("Dockerfile has no pinned BASE_IMAGE")
    base = match.group(1)
    checks = (ROOT / "tests/functional.sql").read_text()
    enable = (ROOT / "sql/enable-extensions.sql").read_text()

    with volume() as data:
        with server(args.image, data) as name:
            print("Fresh volume:", sql(name, checks), flush=True)
            sql(name, "CREATE TABLE retained (value text); INSERT INTO retained VALUES ('fresh');")
        with server(args.image, data) as name:
            if sql(name, "SELECT value FROM retained") != "fresh":
                raise AssertionError("Restart lost data")
            print("Restart:", sql(name, checks), flush=True)

    with volume() as data:
        with server(base, data) as name:
            sql(name, "CREATE TABLE retained (value text); INSERT INTO retained VALUES ('existing');")
        with server(args.image, data) as name:
            if sql(name, "SELECT count(*) FROM pg_extension WHERE extname='mobilitydb'") != "0":
                raise AssertionError("Image startup unexpectedly modified an existing database")
            sql(name, enable)
            sql(name, enable)  # idempotent activation
            if sql(name, "SELECT value FROM retained") != "existing":
                raise AssertionError("Image replacement lost data")
            print("Existing volume:", sql(name, checks), flush=True)
            sql(name, "CREATE TABLE durable_trip (trip tgeompoint); INSERT INTO durable_trip VALUES ('Point(1 2)@2026-01-01 00:00:00+00');")
        with server(args.image, data) as name:
            if sql(name, "SELECT count(*) FROM durable_trip") != "1":
                raise AssertionError("Restart lost temporal data")
            print("Existing volume restart:", sql(name, checks), flush=True)
    print("PASS: fresh init, restart, retained-volume activation, temporal storage, interpolation, gaps, GiST and routing")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as exc:
        print(exc.stdout or "")
        print(exc.stderr or "")
        raise
