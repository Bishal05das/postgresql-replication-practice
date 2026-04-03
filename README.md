# postgresql-replication-practice

# PostgreSQL Streaming Replication (Primary → Replica) with Docker

This guide demonstrates how to set up **PostgreSQL streaming replication** using Docker, including:

* Running a primary database
* Generating continuous writes
* Creating a replica from a live system
* Verifying replication

---

## 🚀 1. Start the Primary

```bash
docker compose up -d pg-primary
```

Verify:

```bash
docker ps
docker exec -it pg-primary psql -U appuser -d appdb -c "SELECT now();"
```

---

## 🔄 2. Start Continuous Writes

Run in another terminal:

```bash
while true; do
  docker exec -i pg-primary psql -U appuser -d appdb \
    -c "INSERT INTO events(message) VALUES ('write at ' || now());" >/dev/null
  sleep 1
done
```

Monitor row count:

```bash
watch -n 1 "docker exec -i pg-primary psql -U appuser -d appdb -t -c 'SELECT count(*) FROM events;'"
```

---

## 📦 3. Create Replica While Primary Is Running

Create a volume for replica data:

```bash
docker volume create replica_data
```

Take a base backup using `pg_basebackup`:

```bash
docker run --rm \
  --network pg-replication-lab_default \
  -e PGPASSWORD=replpass \
  -v replica_data:/var/lib/postgresql/data \
  postgres:15 \
  bash -c "
    rm -rf /var/lib/postgresql/data/* &&
    pg_basebackup \
      -h pg-primary \
      -p 5432 \
      -U replicator \
      -D /var/lib/postgresql/data \
      -Fp \
      -Xs \
      -P \
      -R
  "
```
##  Give replica a custom name

```bash
docker run --rm \
  --network pg-replication-lab_default \
  -v replica_data:/var/lib/postgresql/data \
  postgres:16 \
  bash -c "
    echo \"primary_conninfo = 'host=pg-primary port=5432 user=replicator password=replpass application_name=replica1'\" >> /var/lib/postgresql/data/postgresql.auto.conf
  "
```
### What this does:

* Copies a **consistent snapshot** of the primary
* Streams required WAL (`-Xs`)
* Shows progress (-P)
* Automatically configures standby (`-R`)

👉 This does 2 things automatically:

Creates:
standby.signal
Writes connection config:
primary_conninfo = 'host=pg-primary user=replicator password=replpass'

👉 This turns it into a replica automatically

---

## 🟢 4. Start the Replica

```bash
docker run -d \
  --name pg-replica \
  --network pg-replication-lab_default \
  -p 5433:5432 \
  -e POSTGRES_PASSWORD=apppass \
  -v replica_data:/var/lib/postgresql/data \
  postgres:15
```

---

## 🔍 5. Verify Replication

### On Primary

```bash
docker exec -it pg-primary psql -U appuser -d appdb -c \
"SELECT application_name, state, sync_state, sent_lsn, write_lsn, flush_lsn, replay_lsn FROM pg_stat_replication;"
```

---

### On Replica

Check standby mode:

```bash
docker exec -it pg-replica psql -U appuser -d appdb -c \
"SELECT pg_is_in_recovery();"
```

Expected output:

```text
 t
```

---

### Check WAL Receiver Status

```bash
docker exec -it pg-replica psql -U appuser -d appdb -c \
"SELECT status, receive_start_lsn, written_lsn, flushed_lsn, latest_end_lsn FROM pg_stat_wal_receiver;"
```

---

## 📊 6. Compare Data

### Primary:

```bash
docker exec -it pg-primary psql -U appuser -d appdb -c "SELECT count(*) FROM events;"
```

### Replica:

```bash
docker exec -it pg-replica psql -U appuser -d appdb -c "SELECT count(*) FROM events;"
```

💡 Replica may lag slightly, then catch up (async replication)

---

## 🧠 Key Concepts

* **WAL (Write-Ahead Log)** is streamed from primary to replica
* Replica replays WAL to stay in sync
* `pg_basebackup` initializes replica from live primary
* `standby.signal` enables replica mode



